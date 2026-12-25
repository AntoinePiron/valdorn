extends ValdornTestSuite

## Unit tests for WorldCamera lifecycle, integer zoom, signals, snapping, and bounds clamping.

var _camera: WorldCamera


func before_each() -> void:
	_camera = WorldCamera.new()
	tree.root.add_child(_camera)
	_camera.configure_bounds(Vector2(1024.0, 1024.0))
	_camera.center_on(Vector2(512.0, 512.0))


func after_each() -> void:
	if _camera != null:
		if _camera.get_parent() != null:
			_camera.get_parent().remove_child(_camera)
		_camera.free()
		_camera = null


func test_default_zoom_is_3x_and_synced_with_camera() -> void:
	assert_approx(_camera.get_zoom_level(), 3.0)
	assert_approx(_camera.zoom.x, 3.0)
	assert_approx(_camera.zoom.y, 3.0)


func test_zoom_steps_emit_signal_and_respect_bounds() -> void:
	var emitted: Array = []
	_camera.zoom_changed.connect(func(level: float) -> void: emitted.append(level))

	_camera.zoom_in()
	assert_approx(_camera.get_zoom_level(), 4.0)
	assert_approx(_camera.zoom.x, 4.0)
	assert_eq(emitted.size(), 1, "Single zoom_in should emit once")
	if emitted.size() >= 1:
		assert_approx(float(emitted[0]), 4.0)

	# Clamp at maximum (6.0) and confirm no redundant emissions after reaching cap
	_camera.zoom_in() # 5.0
	_camera.zoom_in() # 6.0
	var count_at_max: int = emitted.size()
	assert_eq(count_at_max, 3)
	_camera.zoom_in()
	_camera.zoom_in()
	assert_approx(_camera.get_zoom_level(), 6.0, 0.001, "Max zoom should clamp to 6.0")
	assert_approx(_camera.zoom.x, 6.0)
	assert_eq(emitted.size(), count_at_max, "Clamped zoom_in must not emit zoom_changed")

	# Clamp at minimum (1.0)
	for _i: int in range(10):
		_camera.zoom_out()
	assert_approx(_camera.get_zoom_level(), 1.0, 0.001, "Min zoom should clamp to 1.0")
	assert_approx(_camera.zoom.x, 1.0)
	assert_eq(emitted.size(), count_at_max + 5, "Should emit 5 steps from 6.0 down to 1.0")


func test_center_on_clamps_and_snaps_to_pixels() -> void:
	_camera.center_on(Vector2(512.4, 512.6))
	assert_approx(_camera.global_position.x, 512.0, 0.001, "Should round down .4")
	assert_approx(_camera.global_position.y, 513.0, 0.001, "Should round up .6")

	_camera.center_on(Vector2(-5000.0, -5000.0))
	assert_approx(_camera.global_position.x, -64.0)
	assert_approx(_camera.global_position.y, -64.0)

	_camera.center_on(Vector2(5000.0, 5000.0))
	assert_approx(_camera.global_position.x, 1088.0)
	assert_approx(_camera.global_position.y, 1088.0)


func test_configure_bounds_reclamps_existing_position() -> void:
	_camera.center_on(Vector2(900.0, 900.0))
	_camera.configure_bounds(Vector2(512.0, 512.0))
	assert_approx(_camera.global_position.x, 576.0)
	assert_approx(_camera.global_position.y, 576.0)
