extends ValdornTestSuite

## Unit tests for weighted AStarGrid2D navigation via PathfindingGrid.

const GAME_STATE_SCRIPT: GDScript = preload("res://scripts/core/game_state.gd")

var _world: WorldMap
var _state: Node
var _buildings: BuildingManager
var _grid: PathfindingGrid


func before_each() -> void:
	_world = WorldMap.new()
	_world.generate_world(ValdornConstants.DEFAULT_MAP_SEED)
	_state = GAME_STATE_SCRIPT.new()
	_state.reset_state()
	_buildings = BuildingManager.new()
	tree.root.add_child(_buildings)
	_buildings.world_map = _world
	_buildings.game_state = _state
	_grid = PathfindingGrid.new()
	_grid.rebuild(_world, _buildings)


func after_each() -> void:
	if _buildings != null:
		_buildings.clear_all()
		if _buildings.get_parent() != null:
			_buildings.get_parent().remove_child(_buildings)
		_buildings.free()
		_buildings = null
	if _state != null:
		_state.free()
		_state = null
	if _world != null:
		_world.free()
		_world = null


func test_finds_path_on_open_grass_and_avoids_water() -> void:
	var center := Vector2i(_world.map_width / 2, _world.map_height / 2)
	var dest: Vector2i = center + Vector2i(3, 2)
	var route: Array[Vector2i] = _grid.find_path(center, dest)
	assert_gt(float(route.size()), 0.0, "Should find path across central clearing")
	assert_eq(route[route.size() - 1], dest)

	var water_cell := Vector2i(-1, -1)
	for cell_var: Variant in _world.terrain_grid.keys():
		if _world.terrain_grid[cell_var] == ValdornConstants.TerrainType.WATER:
			water_cell = cell_var
			break
	assert_ne(water_cell, Vector2i(-1, -1))
	assert_true(_grid.is_solid(water_cell), "Water must be solid in pathfinding grid")
	assert_eq(_grid.find_path(center, water_cell).size(), 0, "Cannot path onto water")


func test_stone_path_gives_speed_multiplier() -> void:
	var center := Vector2i(_world.map_width / 2, _world.map_height / 2)
	assert_approx(_grid.get_move_speed_multiplier(center, _buildings), 1.0)
	var path_b: BuildingInstance = _buildings.place_building(ValdornConstants.BuildingType.PATH, center)
	assert_true(path_b != null)
	_grid.update_cell(center, _world, _buildings)
	assert_gt(_grid.get_move_speed_multiplier(center, _buildings), 1.2, "Stone path should speed movement")


func test_find_path_to_adjacent_reaches_solid_keep() -> void:
	var keep: BuildingInstance = _buildings.place_initial_keep()
	assert_true(keep != null)
	_grid.rebuild(_world, _buildings)
	assert_true(_grid.is_solid(keep.origin), "Keep cells must be solid")

	var start: Vector2i = keep.origin + Vector2i(5, 0)
	var occ: Array[Vector2i] = keep.get_occupied_cells()
	var route: Array[Vector2i] = _grid.find_path_to_adjacent(start, occ)
	assert_gt(float(route.size()), 0.0, "Should route to a walkable tile adjacent to the Keep")
	var last_cell: Vector2i = route[route.size() - 1]
	assert_true(_grid.is_adjacent_to_any(last_cell, occ), "Final cell must touch Keep footprint")


func test_update_cell_unblocks_depleted_stone_deposit() -> void:
	var stone_cell := Vector2i(-1, -1)
	for cell_var: Variant in _world.terrain_grid.keys():
		if _world.terrain_grid[cell_var] == ValdornConstants.TerrainType.STONE_DEPOSIT:
			stone_cell = cell_var
			break
	assert_ne(stone_cell, Vector2i(-1, -1))
	assert_true(_grid.is_solid(stone_cell), "Intact stone deposit must be solid")

	var harvested: Dictionary = _world.harvest_resource(stone_cell, 999)
	assert_true(bool(harvested.get("depleted", false)))
	_grid.update_cell(stone_cell, _world, _buildings)
	assert_false(_grid.is_solid(stone_cell), "Depleted stone deposit should become walkable")


func test_astar_prefers_stone_path_over_rough_terrain() -> void:
	var center := Vector2i(_world.map_width / 2, _world.map_height / 2)
	var start: Vector2i = center + Vector2i(-3, 0)
	var dest: Vector2i = center + Vector2i(3, 0)

	# Clear corridor on two parallel rows: row 0 = rough forest, row 1 = stone path.
	for dx: int in range(-3, 4):
		var c0 := center + Vector2i(dx, 0)
		var c1 := center + Vector2i(dx, 1)
		_world.terrain_grid[c0] = ValdornConstants.TerrainType.GRASS
		_world.resource_grid.erase(c0)
		_world.terrain_grid[c1] = ValdornConstants.TerrainType.GRASS
		_world.resource_grid.erase(c1)

	for dx: int in range(-2, 3):
		var rough := center + Vector2i(dx, 0)
		_world.terrain_grid[rough] = ValdornConstants.TerrainType.FOREST
		var road := center + Vector2i(dx, 1)
		_buildings.place_building(ValdornConstants.BuildingType.PATH, road, true, true)

	_grid.rebuild(_world, _buildings)
	var route: Array[Vector2i] = _grid.find_path(start, dest)
	assert_gt(float(route.size()), 0.0, "Should find a route around/across the corridor")

	var used_path_tiles: int = 0
	for step: Vector2i in route:
		var b: BuildingInstance = _buildings.get_building_at(step)
		if b != null and b.type == ValdornConstants.BuildingType.PATH:
			used_path_tiles += 1
	assert_gt(float(used_path_tiles), 0.0, "A* should prefer low-weight PATH tiles over rough forest")
