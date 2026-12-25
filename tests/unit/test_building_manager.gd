extends ValdornTestSuite

## Unit tests for BuildingManager placement, construction, stats, and demolition refunds.

const GAME_STATE_SCRIPT: GDScript = preload("res://scripts/core/game_state.gd")

var _world: WorldMap
var _state: Node
var _manager: BuildingManager


func before_each() -> void:
	_world = WorldMap.new()
	_world.generate_world(ValdornConstants.DEFAULT_MAP_SEED)
	_state = GAME_STATE_SCRIPT.new()
	_state.reset_state()
	_manager = BuildingManager.new()
	_manager.world_map = _world
	_manager.game_state = _state


func after_each() -> void:
	if _manager != null:
		_manager.clear_all()
		_manager.free()
		_manager = null
	if _state != null:
		_state.free()
		_state = null
	if _world != null:
		_world.free()
		_world = null


func _find_open_cell(footprint: Vector2i) -> Vector2i:
	var center := Vector2i(_world.map_width / 2, _world.map_height / 2)
	for radius: int in range(0, 12):
		for dy: int in range(-radius, radius + 1):
			for dx: int in range(-radius, radius + 1):
				var candidate: Vector2i = center + Vector2i(dx, dy)
				if bool(_manager.can_place(ValdornConstants.BuildingType.COTTAGE, candidate, false)["ok"]):
					if footprint == Vector2i(2, 2):
						return candidate
				if bool(_manager.can_place(ValdornConstants.BuildingType.PATH, candidate, false)["ok"]):
					if footprint == Vector2i(1, 1):
						return candidate
	return Vector2i(-1, -1)


func test_initial_keep_placed_near_center_with_housing_and_storage() -> void:
	var keep: BuildingInstance = _manager.place_initial_keep()
	assert_true(keep != null, "Initial Keep should be placed")
	assert_true(keep.is_constructed, "Initial Keep must start completed")
	assert_eq(_manager.get_housing_capacity(), 4)
	assert_eq(_manager.get_storage_capacity(), 200)
	assert_false(_manager.is_cell_walkable(keep.origin), "Keep footprint should block walking")


func test_can_place_validates_bounds_terrain_overlap_and_cost() -> void:
	var oob_check: Dictionary = _manager.can_place(ValdornConstants.BuildingType.COTTAGE, Vector2i(-1, -1))
	assert_false(bool(oob_check["ok"]), "Out-of-bounds placement must fail")

	var water_cell := Vector2i(-1, -1)
	for cell_var: Variant in _world.terrain_grid.keys():
		if _world.terrain_grid[cell_var] == ValdornConstants.TerrainType.WATER:
			water_cell = cell_var
			break
	assert_ne(water_cell, Vector2i(-1, -1), "Test map must contain water")
	var water_check: Dictionary = _manager.can_place(ValdornConstants.BuildingType.PATH, water_cell)
	assert_false(bool(water_check["ok"]), "Building on water must fail")

	var keep: BuildingInstance = _manager.place_initial_keep()
	assert_true(keep != null)
	var overlap_check: Dictionary = _manager.can_place(ValdornConstants.BuildingType.COTTAGE, keep.origin)
	assert_false(bool(overlap_check["ok"]), "Overlapping an existing building must fail")

	_state.add_resource(ValdornConstants.ResourceType.WOOD, -9999)
	var open_cell: Vector2i = _find_open_cell(Vector2i(2, 2))
	var afford_check: Dictionary = _manager.can_place(ValdornConstants.BuildingType.COTTAGE, open_cell, true)
	assert_false(bool(afford_check["ok"]), "Placement must fail when resources are insufficient")


func test_place_building_deducts_resources_and_creates_site() -> void:
	_manager.place_initial_keep()
	var origin: Vector2i = _find_open_cell(Vector2i(2, 2))
	assert_ne(origin, Vector2i(-1, -1))

	var wood_before: int = _state.get_resource(ValdornConstants.ResourceType.WOOD)
	var stone_before: int = _state.get_resource(ValdornConstants.ResourceType.STONE)
	var cottage: BuildingInstance = _manager.place_building(ValdornConstants.BuildingType.COTTAGE, origin)

	assert_true(cottage != null, "Cottage should place successfully")
	assert_false(cottage.is_constructed, "Cottage should start as a construction site")
	assert_eq(_state.get_resource(ValdornConstants.ResourceType.WOOD), wood_before - 10)
	assert_eq(_state.get_resource(ValdornConstants.ResourceType.STONE), stone_before - 4)
	assert_eq(_manager.get_housing_capacity(), 4, "Unfinished cottage must not add housing yet")


func test_path_builds_instantly_and_stays_walkable() -> void:
	var origin: Vector2i = _find_open_cell(Vector2i(1, 1))
	assert_ne(origin, Vector2i(-1, -1))
	var stone_before: int = _state.get_resource(ValdornConstants.ResourceType.STONE)

	var path_b: BuildingInstance = _manager.place_building(ValdornConstants.BuildingType.PATH, origin)
	assert_true(path_b != null)
	assert_true(path_b.is_constructed, "Stone path should build instantly")
	assert_true(_manager.is_cell_walkable(origin), "Stone path must remain walkable")
	assert_eq(_state.get_resource(ValdornConstants.ResourceType.STONE), stone_before - 1)


func test_advance_construction_completes_building_and_updates_stats() -> void:
	_manager.place_initial_keep()
	var origin: Vector2i = _find_open_cell(Vector2i(2, 2))
	var cottage: BuildingInstance = _manager.place_building(ValdornConstants.BuildingType.COTTAGE, origin)
	assert_true(cottage != null)

	var completed_events: Array = []
	_manager.building_completed.connect(func(b: BuildingInstance) -> void: completed_events.append(b.id))

	var done_half: bool = _manager.advance_construction(cottage.id, 20.0)
	assert_false(done_half)
	assert_approx(cottage.get_progress_ratio(), 0.5)
	assert_eq(_manager.get_housing_capacity(), 4)

	var done_full: bool = _manager.advance_construction(cottage.id, 25.0)
	assert_true(done_full)
	assert_true(cottage.is_constructed)
	assert_eq(_manager.get_housing_capacity(), 8)
	assert_eq(completed_events.size(), 1)


func test_remove_building_frees_cells_and_refunds_half_cost() -> void:
	var origin: Vector2i = _find_open_cell(Vector2i(2, 2))
	var cottage: BuildingInstance = _manager.place_building(ValdornConstants.BuildingType.COTTAGE, origin)
	assert_true(cottage != null)

	var wood_after_build: int = _state.get_resource(ValdornConstants.ResourceType.WOOD)
	var stone_after_build: int = _state.get_resource(ValdornConstants.ResourceType.STONE)

	var removed: bool = _manager.remove_building(origin, 0.5)
	assert_true(removed)
	assert_eq(_manager.get_building_at(origin), null)
	assert_eq(_state.get_resource(ValdornConstants.ResourceType.WOOD), wood_after_build + 5)
	assert_eq(_state.get_resource(ValdornConstants.ResourceType.STONE), stone_after_build + 2)
	assert_true(bool(_manager.can_place(ValdornConstants.BuildingType.COTTAGE, origin)["ok"]))


func test_cannot_remove_keep() -> void:
	var keep: BuildingInstance = _manager.place_initial_keep()
	assert_true(keep != null)
	assert_false(_manager.remove_building(keep.origin))
	assert_true(_manager.get_building_at(keep.origin) != null)


func test_clear_all_resets_occupancy_and_stats() -> void:
	var keep: BuildingInstance = _manager.place_initial_keep()
	assert_true(keep != null)
	_manager.clear_all()
	assert_eq(_manager.buildings.size(), 0)
	assert_eq(_manager.cell_to_building.size(), 0)
	assert_eq(_manager.get_housing_capacity(), 0)
	assert_eq(_manager.get_storage_capacity(), 0)
