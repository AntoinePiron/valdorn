extends ValdornTestSuite

## Unit & integration tests for M4 seasons, survival needs, alerts, and production chains.

const GAME_STATE_SCRIPT: GDScript = preload("res://scripts/core/game_state.gd")

var _world: WorldMap
var _state: Node
var _buildings: BuildingManager
var _villagers: VillagerManager
var _survival: SurvivalSystem


func before_each() -> void:
	_world = WorldMap.new()
	_world.generate_world(ValdornConstants.DEFAULT_MAP_SEED)
	_state = GAME_STATE_SCRIPT.new()
	_state.reset_state()
	_buildings = BuildingManager.new()
	tree.root.add_child(_buildings)
	_buildings.world_map = _world
	_buildings.game_state = _state
	_buildings.place_initial_keep()

	_villagers = VillagerManager.new()
	tree.root.add_child(_villagers)
	_villagers.initialize(_world, _buildings, _state)
	_villagers.spawn_starting_villagers()
	_survival = SurvivalSystem.new()


func after_each() -> void:
	if _villagers != null:
		_villagers.clear_all()
		if _villagers.get_parent() != null:
			_villagers.get_parent().remove_child(_villagers)
		_villagers.free()
		_villagers = null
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
	_survival = null


func _clear_area(origin: Vector2i, size: Vector2i) -> void:
	for dy: int in range(size.y):
		for dx: int in range(size.x):
			var c: Vector2i = origin + Vector2i(dx, dy)
			_world.terrain_grid[c] = ValdornConstants.TerrainType.GRASS
			_world.resource_grid.erase(c)
			_villagers.pathfinding.update_cell(c, _world, _buildings)


func _get_keep() -> BuildingInstance:
	return _buildings.get_nearest_building_of_types(
		Vector2i(_world.map_width / 2, _world.map_height / 2),
		[ValdornConstants.BuildingType.KEEP],
		true
	)


func test_woodshed_splitter_crafts_wood_into_firewood() -> void:
	var keep: BuildingInstance = _get_keep()
	var shed_origin: Vector2i = keep.origin + Vector2i(3, 0)
	_clear_area(shed_origin, Vector2i(2, 1))
	var shed: BuildingInstance = _buildings.place_building(ValdornConstants.BuildingType.WOODSHED, shed_origin, true, true)
	assert_true(shed != null)

	var splitter: VillagerData = _villagers.spawn_villager(ValdornConstants.JobType.WOODSPLITTER, keep.origin + Vector2i(2, 0))
	assert_true(splitter != null)

	var wood_before: int = _state.get_resource(ValdornConstants.ResourceType.WOOD)
	var fw_before: int = _state.get_resource(ValdornConstants.ResourceType.FIREWOOD)

	for _i: int in range(60):
		_villagers.tick(0.25)
		if _state.get_resource(ValdornConstants.ResourceType.FIREWOOD) > fw_before:
			break

	assert_eq(_state.get_resource(ValdornConstants.ResourceType.WOOD), wood_before - 2)
	assert_eq(_state.get_resource(ValdornConstants.ResourceType.FIREWOOD), fw_before + 4)


func test_bakery_baker_bakes_wheat_into_bread() -> void:
	_state.add_resource(ValdornConstants.ResourceType.WHEAT, 10)
	var keep: BuildingInstance = _get_keep()
	var bakery_origin: Vector2i = keep.origin + Vector2i(-3, 0)
	_clear_area(bakery_origin, Vector2i(2, 2))
	var bakery: BuildingInstance = _buildings.place_building(ValdornConstants.BuildingType.BAKERY, bakery_origin, true, true)
	assert_true(bakery != null)

	var baker: VillagerData = _villagers.spawn_villager(ValdornConstants.JobType.BAKER, keep.origin + Vector2i(-1, 0))
	assert_true(baker != null)

	var wheat_before: int = _state.get_resource(ValdornConstants.ResourceType.WHEAT)
	var bread_before: int = _state.get_resource(ValdornConstants.ResourceType.BREAD)

	for _i: int in range(60):
		_villagers.tick(0.25)
		if _state.get_resource(ValdornConstants.ResourceType.BREAD) > bread_before:
			break

	assert_eq(_state.get_resource(ValdornConstants.ResourceType.WHEAT), wheat_before - 2)
	assert_eq(_state.get_resource(ValdornConstants.ResourceType.BREAD), bread_before + 4)


func test_farmer_plants_grows_and_harvests_wheat_seasonally() -> void:
	var keep: BuildingInstance = _get_keep()
	var farm_origin: Vector2i = keep.origin + Vector2i(0, 3)
	_clear_area(farm_origin, Vector2i(2, 2))
	var farm: BuildingInstance = _buildings.place_building(ValdornConstants.BuildingType.FARM, farm_origin, true, true)
	assert_true(farm != null)

	var farmer: VillagerData = _villagers.spawn_villager(ValdornConstants.JobType.FARMER, farm_origin + Vector2i(-1, 0))
	assert_true(farmer != null)

	# Spring: farmer plants the fallow farm.
	_state.set_season(ValdornConstants.Season.SPRING, 1, 1)
	for _i: int in range(30):
		_villagers.tick(0.2)
		if farm.crop_stage == BuildingInstance.CropStage.PLANTED:
			break
	assert_eq(farm.crop_stage, BuildingInstance.CropStage.PLANTED)

	# Advance days across Summer until ripe.
	_state.set_season(ValdornConstants.Season.SUMMER, 1, 1)
	for _d: int in range(12):
		_buildings.advance_farm_growth(ValdornConstants.Season.SUMMER)
	assert_eq(farm.crop_stage, BuildingInstance.CropStage.RIPE)

	# Autumn: farmer harvests ripe wheat and hauls it to the Keep.
	_state.set_season(ValdornConstants.Season.AUTUMN, 1, 1)
	var wheat_before: int = _state.get_resource(ValdornConstants.ResourceType.WHEAT)
	for _i: int in range(100):
		_villagers.tick(0.2)
		if _state.get_resource(ValdornConstants.ResourceType.WHEAT) > wheat_before:
			break
	assert_gt(float(_state.get_resource(ValdornConstants.ResourceType.WHEAT)), float(wheat_before))

	# Winter freezes farming and applies frost to remaining planted crops.
	farm.plant_crop()
	_state.set_season(ValdornConstants.Season.WINTER, 1, 1)
	_survival.process_day(_state, _buildings, _villagers)
	assert_eq(farm.crop_stage, BuildingInstance.CropStage.FALLOW)
	farmer.clear_task()
	_villagers.tick(0.1)
	assert_eq(farmer.state, VillagerData.State.IDLE)


func test_daily_food_consumption_prefers_bread_and_tracks_hunger() -> void:
	# 4 villagers: Bread feeds 2 each -> should consume 2 Bread and 0 Berries.
	var bread_before: int = _state.get_resource(ValdornConstants.ResourceType.BREAD)
	var berries_before: int = _state.get_resource(ValdornConstants.ResourceType.BERRIES)
	var summary: Dictionary = _survival.process_day(_state, _buildings, _villagers)
	assert_eq(int(summary["bread_used"]), 2)
	assert_eq(int(summary["berries_used"]), 0)
	assert_eq(int(summary["fed"]), 4)
	assert_eq(_state.get_resource(ValdornConstants.ResourceType.BREAD), bread_before - 2)
	assert_eq(_state.get_resource(ValdornConstants.ResourceType.BERRIES), berries_before)

	# Empty all food -> hunger decays across villagers.
	_state.add_resource(ValdornConstants.ResourceType.BREAD, -999)
	_state.add_resource(ValdornConstants.ResourceType.BERRIES, -999)
	var starvation_summary: Dictionary = _survival.process_day(_state, _buildings, _villagers)
	assert_eq(int(starvation_summary["unfed"]), 4)
	for v: VillagerData in _villagers.villagers.values():
		assert_approx(v.hunger, 100.0 - SurvivalSystem.FOOD_HUNGER_DECAY)


func test_winter_firewood_heating_and_cold_decay() -> void:
	_state.set_season(ValdornConstants.Season.WINTER, 1, 1)
	var fw_before: int = _state.get_resource(ValdornConstants.ResourceType.FIREWOOD)
	var heated: Dictionary = _survival.process_day(_state, _buildings, _villagers)
	assert_eq(int(heated["firewood_used"]), SurvivalSystem.WINTER_FIREWOOD_PER_DWELLING)
	assert_eq(_state.get_resource(ValdornConstants.ResourceType.FIREWOOD), fw_before - SurvivalSystem.WINTER_FIREWOOD_PER_DWELLING)
	for v: VillagerData in _villagers.villagers.values():
		assert_approx(v.warmth, 100.0)

	# Exhaust firewood -> warmth drops and efficiency degrades once cold.
	_state.add_resource(ValdornConstants.ResourceType.FIREWOOD, -999)
	for _d: int in range(3):
		_survival.process_day(_state, _buildings, _villagers)
	var sample_v: VillagerData = _villagers.villagers.values()[0]
	assert_true(sample_v.warmth < 40.0, "Warmth should drop below 40 after 3 unheated winter days")
	assert_true(sample_v.get_work_efficiency() < 1.0, "Cold villager should lose work efficiency")


func test_shortage_alerts_trigger_and_clear() -> void:
	# Healthy spring start has zero alerts.
	assert_eq(_survival.evaluate_alerts(_state, _buildings, _villagers).size(), 0)

	# Trigger empty food + winter firewood + storage full.
	_state.set_season(ValdornConstants.Season.WINTER, 1, 1)
	_state.add_resource(ValdornConstants.ResourceType.BREAD, -999)
	_state.add_resource(ValdornConstants.ResourceType.BERRIES, -999)
	_state.add_resource(ValdornConstants.ResourceType.FIREWOOD, -999)
	var alerts: Array[Dictionary] = _survival.evaluate_alerts(_state, _buildings, _villagers)
	var ids: Array[String] = []
	for a: Dictionary in alerts:
		ids.append(str(a["id"]))
	assert_true(ids.has("food_empty"))
	assert_true(ids.has("firewood_empty"))

	# Replenish resources -> danger alerts clear.
	_state.add_resource(ValdornConstants.ResourceType.BERRIES, 40)
	_state.add_resource(ValdornConstants.ResourceType.FIREWOOD, 30)
	assert_eq(_survival.evaluate_alerts(_state, _buildings, _villagers).size(), 0)


func test_world_map_swaps_seasonal_tilesets() -> void:
	for s: ValdornConstants.Season in ValdornConstants.Season.values():
		_world.apply_season(s)
		assert_eq(_world.current_season, s)
