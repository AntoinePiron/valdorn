class_name TileCursor
extends Node2D

## Crisp pixel-art cursor supporting inspect, building ghost preview, and demolish modes.

signal hovered_cell_changed(cell: Vector2i, in_bounds: bool)
signal placement_feedback_changed(cell: Vector2i, in_bounds: bool, valid: bool, reason: String)

const COLOR_OUTLINE := Color(0.13, 0.11, 0.16, 0.92)
const COLOR_GOLD := Color(0.95, 0.80, 0.36, 1.0)
const COLOR_WATER := Color(0.86, 0.32, 0.30, 0.95)
const COLOR_FILL := Color(0.95, 0.80, 0.36, 0.12)

const COLOR_GHOST_OK := Color(0.68, 1.0, 0.74, 0.80)
const COLOR_GHOST_BAD := Color(1.0, 0.45, 0.45, 0.74)
const COLOR_BORDER_OK := Color(0.36, 0.92, 0.48, 0.95)
const COLOR_BORDER_BAD := Color(0.95, 0.30, 0.28, 0.95)
const COLOR_DEMOLISH_FILL := Color(0.95, 0.30, 0.28, 0.34)

var world_map: WorldMap
var building_manager: BuildingManager

var hovered_cell: Vector2i = Vector2i(-1, -1)
var is_hovering: bool = false
var selected_building_type: int = -1
var demolish_mode: bool = false
var last_placement_valid: bool = false
var last_placement_reason: String = ""


func _ready() -> void:
	z_index = ValdornConstants.Z_CURSOR


func set_build_mode(building_type: int) -> void:
	selected_building_type = building_type
	demolish_mode = false
	_recompute_feedback_and_redraw()


func set_demolish_mode(enabled: bool) -> void:
	demolish_mode = enabled
	if enabled:
		selected_building_type = -1
	_recompute_feedback_and_redraw()


func clear_mode() -> void:
	selected_building_type = -1
	demolish_mode = false
	_recompute_feedback_and_redraw()


func is_in_build_mode() -> bool:
	return selected_building_type >= 0


func refresh_preview() -> void:
	_recompute_feedback_and_redraw()


func _process(_delta: float) -> void:
	if world_map == null:
		_update_hover(Vector2i(-1, -1), false)
		return

	if get_viewport().gui_get_hovered_control() != null:
		_update_hover(Vector2i(-1, -1), false)
		return

	var cell: Vector2i = world_map.world_to_cell(get_global_mouse_position())
	var valid_bounds: bool = world_map.is_in_bounds(cell)
	_update_hover(cell, valid_bounds)


func _update_hover(cell: Vector2i, valid_bounds: bool) -> void:
	if cell == hovered_cell and valid_bounds == is_hovering:
		return
	hovered_cell = cell
	is_hovering = valid_bounds
	_recompute_feedback_and_redraw()
	hovered_cell_changed.emit(hovered_cell, is_hovering)


func _recompute_feedback_and_redraw() -> void:
	var valid: bool = false
	var reason: String = ""
	if is_hovering and is_in_build_mode() and building_manager != null:
		var check: Dictionary = building_manager.can_place(
			selected_building_type as ValdornConstants.BuildingType,
			hovered_cell,
			true
		)
		valid = bool(check["ok"])
		reason = str(check["reason"])
	elif is_hovering and demolish_mode and building_manager != null:
		var b: BuildingInstance = building_manager.get_building_at(hovered_cell)
		if b != null and b.type != ValdornConstants.BuildingType.KEEP:
			valid = true
			reason = ""
		elif b != null:
			valid = false
			reason = "Cannot demolish Keep"
		else:
			valid = false
			reason = "No building here"

	last_placement_valid = valid
	last_placement_reason = reason
	queue_redraw()
	placement_feedback_changed.emit(hovered_cell, is_hovering, valid, reason)


func _draw() -> void:
	if not is_hovering or world_map == null:
		return

	var ts: float = float(ValdornConstants.TILE_SIZE)

	if is_in_build_mode():
		var def: Dictionary = BuildingCatalog.get_definition(
			selected_building_type as ValdornConstants.BuildingType
		)
		if def.is_empty():
			return
		var fp: Vector2i = def["footprint"]
		var origin := Vector2(float(hovered_cell.x) * ts, float(hovered_cell.y) * ts)
		var size := Vector2(float(fp.x) * ts, float(fp.y) * ts)
		var rect := Rect2(origin, size)
		var region := Rect2(def["atlas_region"])
		var tint: Color = COLOR_GHOST_OK if last_placement_valid else COLOR_GHOST_BAD
		var border: Color = COLOR_BORDER_OK if last_placement_valid else COLOR_BORDER_BAD
		draw_rect(rect, Color(border.r, border.g, border.b, 0.16), true)
		draw_texture_rect_region(BuildingManager.BUILDINGS_ATLAS, rect, region, tint)
		draw_rect(rect, border, false, 1.0)
		return

	if demolish_mode:
		var target: BuildingInstance = building_manager.get_building_at(hovered_cell) if building_manager != null else null
		if target != null:
			var origin := Vector2(float(target.origin.x) * ts, float(target.origin.y) * ts)
			var size := Vector2(float(target.footprint.x) * ts, float(target.footprint.y) * ts)
			var rect := Rect2(origin, size)
			var color: Color = COLOR_BORDER_BAD if target.type != ValdornConstants.BuildingType.KEEP else COLOR_GOLD
			draw_rect(rect, COLOR_DEMOLISH_FILL if target.type != ValdornConstants.BuildingType.KEEP else COLOR_FILL, true)
			draw_rect(rect, color, false, 1.5)
		else:
			var origin := Vector2(float(hovered_cell.x) * ts, float(hovered_cell.y) * ts)
			draw_rect(Rect2(origin, Vector2(ts, ts)), Color(0.95, 0.30, 0.28, 0.65), false, 1.0)
		return

	# Default inspect mode: crisp corner brackets
	var origin := Vector2(float(hovered_cell.x) * ts, float(hovered_cell.y) * ts)
	var rect := Rect2(origin, Vector2(ts, ts))
	var terrain: ValdornConstants.TerrainType = world_map.get_terrain(hovered_cell)
	var accent: Color = COLOR_WATER if terrain == ValdornConstants.TerrainType.WATER else COLOR_GOLD

	draw_rect(rect, COLOR_FILL, true)
	var seg: float = 4.0
	var corners: Array[Array] = [
		[origin, Vector2(seg, 0.0), Vector2(0.0, seg)],
		[origin + Vector2(ts, 0.0), Vector2(-seg, 0.0), Vector2(0.0, seg)],
		[origin + Vector2(0.0, ts), Vector2(seg, 0.0), Vector2(0.0, -seg)],
		[origin + Vector2(ts, ts), Vector2(-seg, 0.0), Vector2(0.0, -seg)],
	]
	for corner: Array in corners:
		var p: Vector2 = corner[0]
		var dx: Vector2 = corner[1]
		var dy: Vector2 = corner[2]
		draw_line(p, p + dx, COLOR_OUTLINE, 2.0)
		draw_line(p, p + dy, COLOR_OUTLINE, 2.0)
	for corner: Array in corners:
		var p: Vector2 = corner[0]
		var dx: Vector2 = corner[1]
		var dy: Vector2 = corner[2]
		draw_line(p, p + dx, accent, 1.0)
		draw_line(p, p + dy, accent, 1.0)
