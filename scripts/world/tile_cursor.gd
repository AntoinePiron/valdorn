class_name TileCursor
extends Node2D

## Crisp pixel-art corner-bracket cursor highlighting the hovered tile.

signal hovered_cell_changed(cell: Vector2i, in_bounds: bool)

const COLOR_OUTLINE := Color(0.11, 0.09, 0.11, 0.9)
const COLOR_GOLD := Color(0.84, 0.69, 0.36, 1.0)
const COLOR_WATER := Color(0.77, 0.34, 0.31, 0.95)
const COLOR_FILL := Color(0.84, 0.69, 0.36, 0.12)

var world_map: WorldMap
var hovered_cell: Vector2i = Vector2i(-1, -1)
var is_hovering: bool = false


func _ready() -> void:
	z_index = 10


func _process(_delta: float) -> void:
	if world_map == null:
		_update_hover(Vector2i(-1, -1), false)
		return

	if get_viewport().gui_get_hovered_control() != null:
		_update_hover(Vector2i(-1, -1), false)
		return

	var cell: Vector2i = world_map.world_to_cell(get_global_mouse_position())
	var valid: bool = world_map.is_in_bounds(cell)
	_update_hover(cell, valid)


func _update_hover(cell: Vector2i, valid: bool) -> void:
	if cell == hovered_cell and valid == is_hovering:
		return
	hovered_cell = cell
	is_hovering = valid
	queue_redraw()
	hovered_cell_changed.emit(hovered_cell, is_hovering)


func _draw() -> void:
	if not is_hovering or world_map == null:
		return

	var ts: float = float(ValdornConstants.TILE_SIZE)
	var origin := Vector2(float(hovered_cell.x) * ts, float(hovered_cell.y) * ts)
	var rect := Rect2(origin, Vector2(ts, ts))

	var terrain: ValdornConstants.TerrainType = world_map.get_terrain(hovered_cell)
	var accent: Color = COLOR_WATER if terrain == ValdornConstants.TerrainType.WATER else COLOR_GOLD

	draw_rect(rect, COLOR_FILL, true)

	# Draw dark backing then crisp 4px corner brackets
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
		draw_line(p, p + dx, COLOR_OUTLINE, 2.5)
		draw_line(p, p + dy, COLOR_OUTLINE, 2.5)
	for corner: Array in corners:
		var p: Vector2 = corner[0]
		var dx: Vector2 = corner[1]
		var dy: Vector2 = corner[2]
		draw_line(p, p + dx, accent, 1.0)
		draw_line(p, p + dy, accent, 1.0)
