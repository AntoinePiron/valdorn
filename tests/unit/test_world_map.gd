extends ValdornTestSuite

## Unit tests for procedural WorldMap generation, coordinates, signals, and terrain rules.

var _map: WorldMap


func before_each() -> void:
	_map = WorldMap.new()
	_map.generate_world(ValdornConstants.DEFAULT_MAP_SEED)


func after_each() -> void:
	if _map != null:
		_map.free()
		_map = null


func test_world_generated_signal_emits_seed() -> void:
	var emitted_seeds: Array = []
	_map.world_generated.connect(func(seed_value: int) -> void: emitted_seeds.append(seed_value))
	var custom_seed: int = 4242
	_map.generate_world(custom_seed)
	assert_eq(emitted_seeds.size(), 1, "world_generated should emit once per generation")
	if emitted_seeds.size() >= 1:
		assert_eq(int(emitted_seeds[0]), custom_seed)


func test_deterministic_generation_same_seed() -> void:
	var other := WorldMap.new()
	other.generate_world(ValdornConstants.DEFAULT_MAP_SEED)
	assert_eq(_map.terrain_grid.size(), _map.map_width * _map.map_height)
	assert_eq(_map.terrain_grid.size(), other.terrain_grid.size())
	assert_eq(_map.resource_grid.size(), other.resource_grid.size())

	var terrain_mismatches: int = 0
	for cell_var: Variant in _map.terrain_grid.keys():
		if _map.terrain_grid[cell_var] != other.terrain_grid[cell_var]:
			terrain_mismatches += 1
	assert_eq(terrain_mismatches, 0, "Same seed must produce identical terrain")

	var resource_mismatches: int = 0
	for cell_var: Variant in _map.resource_grid.keys():
		if not other.resource_grid.has(cell_var) or _map.resource_grid[cell_var] != other.resource_grid[cell_var]:
			resource_mismatches += 1
	assert_eq(resource_mismatches, 0, "Same seed must produce identical resource_grid")
	other.free()


func test_different_seed_changes_map() -> void:
	var other := WorldMap.new()
	other.generate_world(ValdornConstants.DEFAULT_MAP_SEED + 777)
	var differences: int = 0
	for cell_var: Variant in _map.terrain_grid.keys():
		if _map.terrain_grid[cell_var] != other.terrain_grid[cell_var]:
			differences += 1
	assert_gt(float(differences), 0.0, "Different seeds should produce distinct terrain")
	other.free()


func test_all_terrain_types_present() -> void:
	var counts: Dictionary = {}
	for t: ValdornConstants.TerrainType in ValdornConstants.TerrainType.values():
		counts[t] = 0
	for value: Variant in _map.terrain_grid.values():
		counts[value] = int(counts.get(value, 0)) + 1
	for t: ValdornConstants.TerrainType in ValdornConstants.TerrainType.values():
		var name_str: String = ValdornConstants.TERRAIN_NAMES.get(t, str(t))
		assert_gt(float(counts[t]), 0.0, "Terrain type missing: %s" % name_str)


func test_central_clearing_is_grass_and_buildable() -> void:
	var center := Vector2i(_map.map_width / 2, _map.map_height / 2)
	for dy: int in range(-2, 3):
		for dx: int in range(-2, 3):
			var c := center + Vector2i(dx, dy)
			assert_eq(_map.get_terrain(c), ValdornConstants.TerrainType.GRASS, "Cell %s should be GRASS" % str(c))
			assert_true(_map.is_buildable(c), "Cell %s should be buildable" % str(c))


func test_early_game_resources_near_center() -> void:
	var center := Vector2i(_map.map_width / 2, _map.map_height / 2)
	var has_near_stone: bool = false
	var has_near_berry: bool = false
	for cell_var: Variant in _map.terrain_grid.keys():
		var cell: Vector2i = cell_var
		if Vector2(cell - center).length() <= 20.0:
			var t: ValdornConstants.TerrainType = _map.terrain_grid[cell]
			if t == ValdornConstants.TerrainType.STONE_DEPOSIT:
				has_near_stone = true
			elif t == ValdornConstants.TerrainType.BERRY_BUSH:
				has_near_berry = true
	assert_true(has_near_stone, "Expected stone deposit within 20 tiles of center")
	assert_true(has_near_berry, "Expected berry bush within 20 tiles of center")


func test_coordinate_roundtrip_negative_and_bounds() -> void:
	var cell := Vector2i(12, 27)
	var world_center: Vector2 = _map.cell_to_world_center(cell)
	assert_eq(_map.world_to_cell(world_center), cell)
	assert_eq(_map.world_to_cell(Vector2(-1.0, -1.0)), Vector2i(-1, -1), "Negative coords should floor")
	assert_true(_map.is_in_bounds(Vector2i(0, 0)))
	assert_true(_map.is_in_bounds(Vector2i(_map.map_width - 1, _map.map_height - 1)))
	assert_false(_map.is_in_bounds(Vector2i(-1, 0)))
	assert_false(_map.is_in_bounds(Vector2i(_map.map_width, _map.map_height)))
	assert_false(_map.is_walkable(Vector2i(-1, 0)), "Out-of-bounds cell must not be walkable")
	assert_false(_map.is_buildable(Vector2i(_map.map_width, _map.map_height)), "Out-of-bounds cell must not be buildable")


func test_walkable_and_buildable_rules() -> void:
	var found: Dictionary = {}
	for cell_var: Variant in _map.terrain_grid.keys():
		var cell: Vector2i = cell_var
		var t: ValdornConstants.TerrainType = _map.terrain_grid[cell]
		if found.has(t):
			continue
		found[t] = true
		match t:
			ValdornConstants.TerrainType.GRASS:
				assert_true(_map.is_walkable(cell), "Grass must be walkable")
				assert_true(_map.is_buildable(cell), "Grass must be buildable")
			ValdornConstants.TerrainType.SHORE:
				assert_true(_map.is_walkable(cell), "Shore must be walkable")
				assert_true(_map.is_buildable(cell), "Shore must be buildable")
			ValdornConstants.TerrainType.WATER:
				assert_false(_map.is_walkable(cell), "Water must not be walkable")
				assert_false(_map.is_buildable(cell), "Water must not be buildable")
			ValdornConstants.TerrainType.STONE_DEPOSIT:
				assert_false(_map.is_walkable(cell), "Stone deposit must not be walkable")
				assert_false(_map.is_buildable(cell), "Stone deposit must not be buildable")
				assert_has(_map.get_resource_info(cell), "amount")
			ValdornConstants.TerrainType.FOREST:
				assert_true(_map.is_walkable(cell), "Forest should remain walkable")
				assert_false(_map.is_buildable(cell), "Forest must be cleared before building")
				assert_has(_map.get_resource_info(cell), "type")
			ValdornConstants.TerrainType.BERRY_BUSH:
				assert_true(_map.is_walkable(cell), "Berry bush should remain walkable")
				assert_false(_map.is_buildable(cell), "Berry bush must be cleared before building")
				assert_has(_map.get_resource_info(cell), "amount")

	for t: ValdornConstants.TerrainType in ValdornConstants.TerrainType.values():
		var name_str: String = ValdornConstants.TERRAIN_NAMES.get(t, str(t))
		assert_has(found, t, "Expected to verify rules for terrain: %s" % name_str)
