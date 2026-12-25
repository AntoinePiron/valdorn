class_name WorldCamera
extends Camera2D

## Pixel-friendly 2D camera supporting WASD/ZQSD, arrows, exact 1:1 drag pan, trackpad, and integer zoom.

signal zoom_changed(zoom_level: float)

const ZOOM_LEVELS: Array[float] = [1.0, 2.0, 3.0, 4.0, 5.0, 6.0]
const BASE_PAN_SPEED: float = 420.0
const TRACKPAD_PAN_SENSITIVITY: float = 4.0
const MAGNIFY_STEP_THRESHOLD: float = 0.14

var _zoom_index: int = 2
var _dragging: bool = false
var _magnify_accum: float = 0.0
var _world_bounds: Rect2 = Rect2(0.0, 0.0, 1024.0, 1024.0)
var _exact_position: Vector2 = Vector2.ZERO


func _ready() -> void:
	_exact_position = global_position
	_apply_zoom(false)


func configure_bounds(world_pixel_size: Vector2) -> void:
	_world_bounds = Rect2(Vector2.ZERO, world_pixel_size)
	_clamp_and_snap()


func center_on(world_pos: Vector2) -> void:
	_exact_position = world_pos
	_clamp_and_snap()


func get_zoom_level() -> float:
	return ZOOM_LEVELS[_zoom_index]


func zoom_in() -> void:
	_step_zoom(1, false)


func zoom_out() -> void:
	_step_zoom(-1, false)


func _process(delta: float) -> void:
	var dir := Vector2.ZERO
	# Physical key checks keep WASD working identically on AZERTY (ZQSD) layouts
	if Input.is_physical_key_pressed(KEY_A) or Input.is_key_pressed(KEY_LEFT):
		dir.x -= 1.0
	if Input.is_physical_key_pressed(KEY_D) or Input.is_key_pressed(KEY_RIGHT):
		dir.x += 1.0
	if Input.is_physical_key_pressed(KEY_W) or Input.is_key_pressed(KEY_UP):
		dir.y -= 1.0
	if Input.is_physical_key_pressed(KEY_S) or Input.is_key_pressed(KEY_DOWN):
		dir.y += 1.0

	if dir != Vector2.ZERO:
		dir = dir.normalized()
		_exact_position += dir * (BASE_PAN_SPEED / zoom.x) * delta
		_clamp_and_snap()


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouseButton:
		var mb: InputEventMouseButton = event
		var over_ui: bool = get_viewport().gui_get_hovered_control() != null

		if mb.button_index == MOUSE_BUTTON_MIDDLE or mb.button_index == MOUSE_BUTTON_RIGHT:
			if mb.pressed and not over_ui:
				_dragging = true
			elif not mb.pressed:
				_dragging = false
		elif mb.pressed and not over_ui:
			if mb.button_index == MOUSE_BUTTON_WHEEL_UP:
				_step_zoom(1, true)
			elif mb.button_index == MOUSE_BUTTON_WHEEL_DOWN:
				_step_zoom(-1, true)

	elif event is InputEventMouseMotion and _dragging:
		var mm: InputEventMouseMotion = event
		# Transform screen-space delta via canvas inverse for exact 1:1 dragging on HiDPI/Retina displays
		var world_delta: Vector2 = get_canvas_transform().affine_inverse().basis_xform(mm.relative)
		_exact_position -= world_delta
		_clamp_and_snap()

	elif event is InputEventPanGesture:
		var pg: InputEventPanGesture = event
		_exact_position += pg.delta * (TRACKPAD_PAN_SENSITIVITY / zoom.x)
		_clamp_and_snap()

	elif event is InputEventMagnifyGesture:
		var mg: InputEventMagnifyGesture = event
		_magnify_accum += mg.factor - 1.0
		if _magnify_accum >= MAGNIFY_STEP_THRESHOLD:
			_magnify_accum = 0.0
			_step_zoom(1, true)
		elif _magnify_accum <= -MAGNIFY_STEP_THRESHOLD:
			_magnify_accum = 0.0
			_step_zoom(-1, true)

	elif event is InputEventKey:
		var key_ev: InputEventKey = event
		if key_ev.pressed and not key_ev.echo:
			if key_ev.ctrl_pressed or key_ev.meta_pressed or key_ev.alt_pressed:
				return
			# Use physical_keycode for top-row +/- so French AZERTY key 6 (keycode KEY_MINUS) does not zoom out.
			if key_ev.keycode == KEY_KP_ADD or key_ev.physical_keycode == KEY_EQUAL:
				_step_zoom(1, false)
			elif key_ev.keycode == KEY_KP_SUBTRACT or key_ev.physical_keycode == KEY_MINUS:
				_step_zoom(-1, false)


func _step_zoom(delta_index: int, keep_cursor_anchor: bool) -> void:
	var next_index: int = clampi(_zoom_index + delta_index, 0, ZOOM_LEVELS.size() - 1)
	if next_index == _zoom_index:
		return

	var cursor_world_before: Vector2 = Vector2.ZERO
	if keep_cursor_anchor and is_inside_tree():
		cursor_world_before = get_global_mouse_position()
	_zoom_index = next_index
	_apply_zoom(true)
	if keep_cursor_anchor and is_inside_tree():
		var cursor_world_after: Vector2 = get_global_mouse_position()
		_exact_position += cursor_world_before - cursor_world_after
	_clamp_and_snap()


func _apply_zoom(emit_signal_flag: bool) -> void:
	var z: float = ZOOM_LEVELS[_zoom_index]
	zoom = Vector2(z, z)
	if emit_signal_flag:
		zoom_changed.emit(z)


func _clamp_and_snap() -> void:
	var margin := Vector2(64.0, 64.0)
	var min_p: Vector2 = _world_bounds.position - margin
	var max_p: Vector2 = _world_bounds.end + margin
	_exact_position.x = clampf(_exact_position.x, min_p.x, max_p.x)
	_exact_position.y = clampf(_exact_position.y, min_p.y, max_p.y)
	# Snap rendered camera position to whole world pixels while preserving fractional drag accumulator
	global_position = _exact_position.round()
