class_name PathfindingGrid
extends RefCounted

## Weighted AStarGrid2D wrapper synchronized with WorldMap and BuildingManager.

const WEIGHT_PATH: float = 0.55
const WEIGHT_OPEN: float = 1.0
const WEIGHT_ROUGH: float = 1.35
const SPEED_MULT_PATH: float = 1.45

const NEIGHBORS_8: Array[Vector2i] = [
	Vector2i(1, 0),
	Vector2i(-1, 0),
	Vector2i(0, 1),
	Vector2i(0, -1),
	Vector2i(1, 1),
	Vector2i(-1, 1),
	Vector2i(1, -1),
	Vector2i(-1, -1),
]

var _astar: AStarGrid2D = AStarGrid2D.new()
var _size: Vector2i = Vector2i.ZERO


func rebuild(world_map: WorldMap, building_manager: BuildingManager) -> void:
	if world_map == null:
		return
	_size = Vector2i(world_map.map_width, world_map.map_height)
	_astar = AStarGrid2D.new()
	_astar.region = Rect2i(Vector2i.ZERO, _size)
	_astar.cell_size = Vector2(float(ValdornConstants.TILE_SIZE), float(ValdornConstants.TILE_SIZE))
	_astar.diagonal_mode = AStarGrid2D.DIAGONAL_MODE_ONLY_IF_NO_OBSTACLES
	_astar.default_compute_heuristic = AStarGrid2D.HEURISTIC_OCTILE
	_astar.default_estimate_heuristic = AStarGrid2D.HEURISTIC_OCTILE
	_astar.update()

	for y: int in range(_size.y):
		for x: int in range(_size.x):
			update_cell(Vector2i(x, y), world_map, building_manager)


func update_cell(cell: Vector2i, world_map: WorldMap, building_manager: BuildingManager) -> void:
	if world_map == null or not _is_in_region(cell):
		return
	var walkable: bool = building_manager.is_cell_walkable(cell) if building_manager != null else world_map.is_walkable(cell)
	_astar.set_point_solid(cell, not walkable)
	if not walkable:
		return

	var weight: float = WEIGHT_OPEN
	var building: BuildingInstance = building_manager.get_building_at(cell) if building_manager != null else null
	if building != null and building.type == ValdornConstants.BuildingType.PATH and building.is_constructed:
		weight = WEIGHT_PATH
	else:
		var terrain: ValdornConstants.TerrainType = world_map.get_terrain(cell)
		if terrain == ValdornConstants.TerrainType.FOREST or terrain == ValdornConstants.TerrainType.BERRY_BUSH:
			weight = WEIGHT_ROUGH
	_astar.set_point_weight_scale(cell, weight)


func is_solid(cell: Vector2i) -> bool:
	if not _is_in_region(cell):
		return true
	return _astar.is_point_solid(cell)


func find_path(from_cell: Vector2i, to_cell: Vector2i) -> Array[Vector2i]:
	var result: Array[Vector2i] = []
	if not _is_in_region(from_cell) or not _is_in_region(to_cell):
		return result
	if from_cell == to_cell:
		return result
	if _astar.is_point_solid(to_cell):
		return result

	var raw: Array[Vector2i] = _astar.get_id_path(from_cell, to_cell)
	if raw.is_empty():
		return result
	# Skip starting cell so callers walk directly toward the next tile.
	for i: int in range(1, raw.size()):
		result.append(raw[i])
	return result


func is_adjacent_to_any(cell: Vector2i, target_cells: Array[Vector2i]) -> bool:
	for target: Vector2i in target_cells:
		var diff: Vector2i = cell - target
		if abs(diff.x) <= 1 and abs(diff.y) <= 1 and cell != target:
			return true
	return false


func find_path_to_adjacent(from_cell: Vector2i, target_cells: Array[Vector2i]) -> Array[Vector2i]:
	var empty: Array[Vector2i] = []
	if not _is_in_region(from_cell) or target_cells.is_empty():
		return empty
	if is_adjacent_to_any(from_cell, target_cells):
		return empty

	var candidates: Dictionary[Vector2i, bool] = {}
	for target: Vector2i in target_cells:
		for offset: Vector2i in NEIGHBORS_8:
			var n: Vector2i = target + offset
			if _is_in_region(n) and not _astar.is_point_solid(n):
				candidates[n] = true

	var best_path: Array[Vector2i] = []
	var best_len: int = 999999
	var candidate_list: Array[Vector2i] = []
	for c: Vector2i in candidates.keys():
		candidate_list.append(c)
	candidate_list.sort_custom(func(a: Vector2i, b: Vector2i) -> bool:
		return Vector2(a - from_cell).length_squared() < Vector2(b - from_cell).length_squared()
	)

	var checked: int = 0
	for c: Vector2i in candidate_list:
		var p: Array[Vector2i] = find_path(from_cell, c)
		if not p.is_empty() and p.size() < best_len:
			best_len = p.size()
			best_path = p
		checked += 1
		if checked >= 6 and not best_path.is_empty():
			break

	return best_path


func get_move_speed_multiplier(cell: Vector2i, building_manager: BuildingManager) -> float:
	if building_manager == null:
		return 1.0
	var b: BuildingInstance = building_manager.get_building_at(cell)
	if b != null and b.type == ValdornConstants.BuildingType.PATH and b.is_constructed:
		return SPEED_MULT_PATH
	return 1.0


func _is_in_region(cell: Vector2i) -> bool:
	return cell.x >= 0 and cell.x < _size.x and cell.y >= 0 and cell.y < _size.y
