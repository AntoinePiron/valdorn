extends SceneTree

## Headless unit test runner for Valdorn.
## Discovers all res://tests/unit/test_*.gd files extending ValdornTestSuite
## and executes every zero-argument method prefixed with "test_".
## Captures runtime engine/script/shader errors via Godot's Logger API so
## runtime errors can never silently pass as [PASS].

const UNIT_DIR: String = "res://tests/unit"


class _TestErrorLogger:
	extends Logger

	var _mutex: Mutex = Mutex.new()
	var _errors: PackedStringArray = []

	func clear() -> void:
		_mutex.lock()
		_errors.clear()
		_mutex.unlock()

	func drain() -> PackedStringArray:
		_mutex.lock()
		var copy: PackedStringArray = _errors.duplicate()
		_errors.clear()
		_mutex.unlock()
		return copy

	func _log_error(
		_function: String,
		file: String,
		line: int,
		code: String,
		rationale: String,
		_editor_notify: bool,
		error_type: int,
		_script_backtraces: Array[ScriptBacktrace]
	) -> void:
		if error_type == ERROR_TYPE_WARNING:
			return
		var detail: String = rationale if not rationale.is_empty() else code
		var entry: String = "Runtime error [%s:%d] %s" % [file, line, detail]
		_mutex.lock()
		_errors.append(entry)
		_mutex.unlock()


var _logger: _TestErrorLogger


func _initialize() -> void:
	_logger = _TestErrorLogger.new()
	OS.add_logger(_logger)
	# Defer test execution until the first process frame so root and autoloads have finished _ready().
	process_frame.connect(_run_all, CONNECT_ONE_SHOT)


func _run_all() -> void:
	var logger: _TestErrorLogger = _logger

	var dir: DirAccess = DirAccess.open(UNIT_DIR)
	if dir == null:
		printerr("ERROR: Could not open unit test directory: %s" % UNIT_DIR)
		OS.remove_logger(logger)
		quit(1)
		return

	var test_files: PackedStringArray = []
	dir.list_dir_begin()
	var entry: String = dir.get_next()
	while not entry.is_empty():
		if not dir.current_is_dir() and entry.begins_with("test_") and entry.ends_with(".gd"):
			test_files.append(entry)
		entry = dir.get_next()
	dir.list_dir_end()
	test_files.sort()

	if test_files.is_empty():
		printerr("ERROR: No unit test files found in %s" % UNIT_DIR)
		OS.remove_logger(logger)
		quit(1)
		return

	var passed: int = 0
	var failed: int = 0

	print("Running Valdorn unit tests from %s..." % UNIT_DIR)
	for file_name: String in test_files:
		var script_path: String = "%s/%s" % [UNIT_DIR, file_name]
		var suite_name: String = file_name.trim_suffix(".gd")
		logger.clear()
		var script: GDScript = load(script_path) as GDScript
		var load_errors: PackedStringArray = logger.drain()

		if script == null or not script.can_instantiate() or not load_errors.is_empty():
			printerr("[FAIL] %s — failed to load or compile script" % suite_name)
			for err: String in load_errors:
				printerr("       -> %s" % err)
			failed += 1
			continue

		var suite_instance: Variant = script.new()
		if not (suite_instance is ValdornTestSuite):
			if suite_instance is Object and not (suite_instance is RefCounted):
				(suite_instance as Object).free()
			printerr("[FAIL] %s — script does not extend ValdornTestSuite" % suite_name)
			failed += 1
			continue

		var suite: ValdornTestSuite = suite_instance
		suite.tree = self
		var test_methods: PackedStringArray = _discover_test_methods(script)

		if test_methods.is_empty():
			printerr("[FAIL] %s — no zero-argument test_* methods found" % suite_name)
			failed += 1
			continue

		for method_name: String in test_methods:
			suite.clear_failures()
			logger.clear()
			suite.before_each()
			suite.call(method_name)
			suite.after_each()
			var runtime_errors: PackedStringArray = logger.drain()

			if suite.has_failures() or not runtime_errors.is_empty():
				failed += 1
				printerr("[FAIL] %s::%s" % [suite_name, method_name])
				for reason: String in suite.get_failures():
					printerr("       -> %s" % reason)
				for err: String in runtime_errors:
					printerr("       -> %s" % err)
			else:
				passed += 1
				print("[PASS] %s::%s" % [suite_name, method_name])

	OS.remove_logger(logger)
	var total: int = passed + failed
	print("Summary — Passed: %d | Failed: %d | Total: %d" % [passed, failed, total])
	if total > 0 and failed == 0:
		quit(0)
	else:
		quit(1)


func _discover_test_methods(script: GDScript) -> PackedStringArray:
	var seen: Dictionary = {}
	var methods: PackedStringArray = []
	for info: Dictionary in script.get_script_method_list():
		var method_name: String = str(info.get("name", ""))
		if not method_name.begins_with("test_"):
			continue
		var args: Array = info.get("args", [])
		if not args.is_empty():
			continue
		if not seen.has(method_name):
			seen[method_name] = true
			methods.append(method_name)
	methods.sort()
	return methods
