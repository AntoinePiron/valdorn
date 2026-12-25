extends ValdornTestSuite

## Unit & integration tests for autonomous VillagerManager simulation.

const GAME_STATE_SCRIPT: GDScript = preload("res://scripts/core/game_state.gd")

var _world: WorldMap
var _state: Node
var _buildings: BuildingManager
var _villagers: VillagerManager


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


func _find_open_cottage_origin() -> Vector2i:
	var center := Vector2i(_world.map_width / 2, _world.map_height / 2)
	for radius: int in range(1, 14):
		for dy: int in range(-radius, radius + 1):
			for dx: int in range(-radius, radius + 1):
				var c: Vector2i = center + Vector2i(dx, dy)
				if bool(_buildings.can_place(ValdornConstants.BuildingType.COTTAGE, c, false)["ok"]):
					return c
	return Vector2i(-1, -1)


func test_starting_villagers_spawn_with_balanced_jobs() -> void:
	assert_eq(_villagers.get_population(), 4)
	var counts: Dictionary = _villagers.get_job_counts()
	assert_eq(int(counts[ValdornConstants.JobType.BUILDER]), 1)
	assert_eq(int(counts[ValdornConstants.JobType.WOODCUTTER]), 1)
	assert_eq(int(counts[ValdornConstants.JobType.MINER]), 1)
	assert_eq(int(counts[ValdornConstants.JobType.GATHERER]), 1)
	assert_eq(int(counts[ValdornConstants.JobType.IDLE]), 0)


func test_adjust_job_count_assigns_and_frees_idle_workers() -> void:
	# Cannot assign when no idle villagers exist
	assert_false(_villagers.adjust_job_count(ValdornConstants.JobType.BUILDER, 1))

	# Free one woodcutter -> becomes idle
	assert_true(_villagers.adjust_job_count(ValdornConstants.JobType.WOODCUTTER, -1))
	var after_free: Dictionary = _villagers.get_job_counts()
	assert_eq(int(after_free[ValdornConstants.JobType.WOODCUTTER]), 0)
	assert_eq(int(after_free[ValdornConstants.JobType.IDLE]), 1)

	# Reassign idle villager to builder
	assert_true(_villagers.adjust_job_count(ValdornConstants.JobType.BUILDER, 1))
	var after_assign: Dictionary = _villagers.get_job_counts()
	assert_eq(int(after_assign[ValdornConstants.JobType.BUILDER]), 2)
	assert_eq(int(after_assign[ValdornConstants.JobType.IDLE]), 0)


func test_builder_walks_to_site_and_completes_cottage() -> void:
	var origin: Vector2i = _find_open_cottage_origin()
	assert_ne(origin, Vector2i(-1, -1))
	var cottage: BuildingInstance = _buildings.place_building(ValdornConstants.BuildingType.COTTAGE, origin)
	assert_true(cottage != null)
	assert_false(cottage.is_constructed)

	for _step: int in range(120):
		_villagers.tick(0.25)
		if cottage.is_constructed:
			break

	assert_true(cottage.is_constructed, "Builder should walk to and complete the Cottage site")
	assert_eq(_buildings.get_housing_capacity(), 8)


func test_woodcutter_harvests_and_deposits_wood() -> void:
	var wood_before: int = _state.get_resource(ValdornConstants.ResourceType.WOOD)
	for _step: int in range(200):
		_villagers.tick(0.25)
		if _state.get_resource(ValdornConstants.ResourceType.WOOD) > wood_before:
			break
	assert_gt(
		float(_state.get_resource(ValdornConstants.ResourceType.WOOD)),
		float(wood_before),
		"Woodcutter should chop forest wood and haul it to the Keep"
	)


func test_miner_and_gatherer_harvest_and_deposit_resources() -> void:
	var stone_before: int = _state.get_resource(ValdornConstants.ResourceType.STONE)
	var berries_before: int = _state.get_resource(ValdornConstants.ResourceType.BERRIES)

	for _step: int in range(240):
		_villagers.tick(0.25)
		if (
			_state.get_resource(ValdornConstants.ResourceType.STONE) > stone_before
			and _state.get_resource(ValdornConstants.ResourceType.BERRIES) > berries_before
		):
			break

	assert_gt(
		float(_state.get_resource(ValdornConstants.ResourceType.STONE)),
		float(stone_before),
		"Miner should extract stone and haul it to the Keep"
	)
	assert_gt(
		float(_state.get_resource(ValdornConstants.ResourceType.BERRIES)),
		float(berries_before),
		"Gatherer should forage berries and haul them to the Keep"
	)


func test_new_settler_arrives_when_housing_increases() -> void:
	var origin: Vector2i = _find_open_cottage_origin()
	var cottage: BuildingInstance = _buildings.place_building(ValdornConstants.BuildingType.COTTAGE, origin, true, true)
	assert_true(cottage != null)
	assert_eq(_buildings.get_housing_capacity(), 8)
	assert_eq(_villagers.get_population(), 4)

	for _step: int in range(60):
		_villagers.tick(0.25)
		if _villagers.get_population() > 4:
			break

	assert_gt(float(_villagers.get_population()), 4.0, "Open housing should attract a new settler")


func test_paused_game_state_freezes_villager_process() -> void:
	var v: VillagerData = _villagers.villagers.values()[0]
	var initial_pos: Vector2 = v.position
	_state.set_time_scale(0.0)
	_villagers._process(1.0)
	assert_eq(v.position, initial_pos, "Paused simulation must not move villagers")
