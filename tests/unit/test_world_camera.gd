extends ValdornTestSuite

## Unit tests for WorldCamera discrete integer zoom and bounds clamping.

var _camera: WorldCamera


func before_each() -> void:
	_camera = WorldCamera.new()
	_camera.configure_bounds(Vector2(1024.0, 1024.0))
	_camera.center_on(Vector2(512.0, 512.0))


func after_each() -> void:
	if _camera != null:
		_camera.free()
		_camera = null


func test_default_zoom_is_3x() -> void:
	assert_approx(_camera.get_zoom_level(), 3.0)


func test_zoom_in_and_out_respect_bounds() -> void:
	for _i: int in range(10):
		_camera.zoom_in()
	assert_approx(_camera.get_zoom_level(), 6.0, 0.001, "Max zoom should clamp to 6.0")

	for _i: int in range(10):
		_camera.zoom_out()
	assert_approx(_camera.get_zoom_level(), 1.0, 0.001, "Min zoom should clamp to 1.0")


func test_center_on_clamps_to_world_bounds() -> void:
	_camera.center_on(Vector2(-5000.0, -5000.0))
	assert_approx(_camera.global_position.x, -64.0)
	assert_approx(_camera.global_position.y, -64.0)

	_camera.center_on(Vector2(5000.0, 5000.0))
	assert_approx(_camera.global_position.x, 1088.0)
	assert_approx(_camera.global_position.y, 1088.0)
