class_name ValdornTestSuite
extends RefCounted

## Minimal zero-dependency unit test base class for Valdorn (Godot 4.8).

var tree: SceneTree
var _failures: PackedStringArray = []


func before_each() -> void:
	pass


func after_each() -> void:
	pass


func clear_failures() -> void:
	_failures.clear()


func has_failures() -> bool:
	return not _failures.is_empty()


func get_failures() -> PackedStringArray:
	return _failures


func _record_failure(message: String) -> void:
	_failures.append(message)


func assert_true(cond: bool, msg: String = "") -> void:
	if not cond:
		_record_failure(msg if not msg.is_empty() else "Expected condition to be true")


func assert_false(cond: bool, msg: String = "") -> void:
	if cond:
		_record_failure(msg if not msg.is_empty() else "Expected condition to be false")


func assert_eq(actual: Variant, expected: Variant, msg: String = "") -> void:
	if actual != expected:
		var detail: String = "Expected %s, got %s" % [str(expected), str(actual)]
		_record_failure("%s (%s)" % [msg, detail] if not msg.is_empty() else detail)


func assert_ne(actual: Variant, unexpected: Variant, msg: String = "") -> void:
	if actual == unexpected:
		var detail: String = "Expected value not to equal %s" % str(unexpected)
		_record_failure("%s (%s)" % [msg, detail] if not msg.is_empty() else detail)


func assert_gt(actual: float, threshold: float, msg: String = "") -> void:
	if not (actual > threshold):
		var detail: String = "Expected %s > %s" % [str(actual), str(threshold)]
		_record_failure("%s (%s)" % [msg, detail] if not msg.is_empty() else detail)


func assert_approx(actual: float, expected: float, epsilon: float = 0.001, msg: String = "") -> void:
	if is_nan(actual) or is_nan(expected) or not (absf(actual - expected) <= epsilon):
		var detail: String = "Expected ~%s (±%s), got %s" % [str(expected), str(epsilon), str(actual)]
		_record_failure("%s (%s)" % [msg, detail] if not msg.is_empty() else detail)


func assert_has(container: Dictionary, key: Variant, msg: String = "") -> void:
	if not container.has(key):
		var detail: String = "Expected dictionary to contain key %s" % str(key)
		_record_failure("%s (%s)" % [msg, detail] if not msg.is_empty() else detail)
