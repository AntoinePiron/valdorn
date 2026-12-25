extends SceneTree

## Headless unit test runner for Valdorn.
## Discovers all res://tests/unit/test_*.gd files extending ValdornTestSuite
## and executes every method prefixed with "test_".

const UNIT_DIR: String = "res://tests/unit"


func _init() -> void:
	var dir: DirAccess = DirAccess.open(UNIT_DIR)
	if dir == null:
		printerr("ERROR: Could not open unit test directory: %s" % UNIT_DIR)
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
		quit(1)
		return

	var passed: int = 0
	var failed: int = 0

	print("Running Valdorn unit tests from %s..." % UNIT_DIR)
	for file_name: String in test_files:
		var script_path: String = "%s/%s" % [UNIT_DIR, file_name]
		var script: GDScript = load(script_path) as GDScript
		if script == null:
			printerr("[FAIL] %s — failed to load script" % file_name)
			failed += 1
			continue

		var suite_instance: Variant = script.new()
		if not (suite_instance is ValdornTestSuite):
			printerr("[FAIL] %s — script does not extend ValdornTestSuite" % file_name)
			failed += 1
			continue

		var suite: ValdornTestSuite = suite_instance
		var suite_name: String = file_name.trim_suffix(".gd")
		var test_methods: PackedStringArray = _discover_test_methods(suite)

		for method_name: String in test_methods:
			suite.clear_failures()
			suite.before_each()
			suite.call(method_name)
			suite.after_each()

			if suite.has_failures():
				failed += 1
				printerr("[FAIL] %s::%s" % [suite_name, method_name])
				for reason: String in suite.get_failures():
					printerr("       -> %s" % reason)
			else:
				passed += 1
				print("[PASS] %s::%s" % [suite_name, method_name])

	var total: int = passed + failed
	print("Summary — Passed: %d | Failed: %d | Total: %d" % [passed, failed, total])
	if total > 0 and failed == 0:
		quit(0)
	else:
		quit(1)


func _discover_test_methods(suite: ValdornTestSuite) -> PackedStringArray:
	var methods: PackedStringArray = []
	for info: Dictionary in suite.get_method_list():
		var method_name: String = str(info.get("name", ""))
		if method_name.begins_with("test_"):
			methods.append(method_name)
	methods.sort()
	return methods
