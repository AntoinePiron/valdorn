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


func _get_villager_by_job(job: ValdornConstants.JobType) -> VillagerData:
	for v: VillagerData in _villagers.villagers.values():
		if v.job == job:
			return v
	return null


func _clear_grass_cell(cell: Vector2i) -> void:
	_world.terrain_grid[cell] = ValdornConstants.TerrainType.GRASS
	_world.resource_grid.erase(cell)
	_villagers.pathfinding.update_cell(cell, _world, _buildings)


func test_builder_recovers_from_mid_build_demolition() -> void:
	var builder: VillagerData = _get_villager_by_job(ValdornConstants.JobType.BUILDER)
	assert_true(builder != null)
	var origin: Vector2i = _find_open_cottage_origin()
	assert_ne(origin, Vector2i(-1, -1))
	var far_start: Vector2i = origin + Vector2i(0, 5)
	_clear_grass_cell(far_start)
	if _buildings.get_building_at(far_start) == null:
		builder.cell = far_start
		builder.position = _world.cell_to_world_center(far_start)

	# Case 1: demolition while MOVING_TO_WORK.
	var site_a: BuildingInstance = _buildings.place_building(ValdornConstants.BuildingType.COTTAGE, origin, true, false)
	assert_true(site_a != null)
	_villagers.tick(0.05)
	assert_eq(builder.state, VillagerData.State.MOVING_TO_WORK)
	assert_true(_buildings.remove_building(origin))
	_villagers.tick(0.05)
	assert_eq(builder.state, VillagerData.State.IDLE)
	assert_eq(builder.target_building_id, -1)

	# Case 2: demolition while actively WORKING.
	var site_b: BuildingInstance = _buildings.place_building(ValdornConstants.BuildingType.COTTAGE, origin, true, false)
	assert_true(site_b != null)
	var adj: Vector2i = origin + Vector2i(0, -1)
	_clear_grass_cell(adj)
	builder.cell = adj
	builder.position = _world.cell_to_world_center(adj)
	builder.clear_task()
	_villagers.tick(0.05)
	assert_eq(builder.state, VillagerData.State.WORKING)
	_villagers.tick(0.2)
	assert_gt(site_b.work_done, 0.0)
	assert_true(_buildings.remove_building(origin))
	_villagers.tick(0.05)
	assert_eq(builder.state, VillagerData.State.IDLE)
	assert_eq(builder.target_building_id, -1)


func test_hauler_reroutes_when_target_storage_demolished_mid_haul() -> void:
	var keep: BuildingInstance = _buildings.get_nearest_building_of_types(
		Vector2i(_world.map_width / 2, _world.map_height / 2),
		[ValdornConstants.BuildingType.KEEP],
		true
	)
	assert_true(keep != null)
	var storage_origin: Vector2i = keep.origin + Vector2i(10, 0)
	for dy: int in range(-1, 3):
		for dx: int in range(-2, 4):
			_clear_grass_cell(storage_origin + Vector2i(dx, dy))
	var storage: BuildingInstance = _buildings.place_building(ValdornConstants.BuildingType.STORAGE, storage_origin, true, true)
	assert_true(storage != null)

	var hauler: VillagerData = _get_villager_by_job(ValdornConstants.JobType.WOODCUTTER)
	assert_true(hauler != null)
	var haul_cell: Vector2i = storage_origin + Vector2i(5, 0)
	_clear_grass_cell(haul_cell)
	hauler.cell = haul_cell
	hauler.position = _world.cell_to_world_center(haul_cell)
	hauler.clear_task()
	hauler.carry_type = ValdornConstants.ResourceType.WOOD
	hauler.carry_amount = 5

	var wood_before: int = _state.get_resource(ValdornConstants.ResourceType.WOOD)
	_villagers.tick(0.05)
	assert_eq(hauler.state, VillagerData.State.MOVING_TO_STORAGE)
	assert_eq(hauler.target_building_id, storage.id)

	# Demolish target Storage mid-haul; hauler must NOT ghost-deposit on empty grass.
	assert_true(_buildings.remove_building(storage_origin))
	var wood_after_demolish: int = _state.get_resource(ValdornConstants.ResourceType.WOOD)
	assert_gt(float(wood_after_demolish), float(wood_before), "Storage demolition should grant refund")
	_villagers.tick(0.05)
	assert_eq(_state.get_resource(ValdornConstants.ResourceType.WOOD), wood_after_demolish, "No ghost deposit before reaching Keep")
	assert_eq(hauler.carry_amount, 5)
	assert_eq(hauler.target_building_id, keep.id)
	assert_eq(hauler.state, VillagerData.State.MOVING_TO_STORAGE)

	for _step: int in range(200):
		_villagers.tick(0.25)
		if hauler.carry_amount == 0:
			break
	assert_eq(hauler.carry_amount, 0)
	assert_eq(_state.get_resource(ValdornConstants.ResourceType.WOOD), wood_after_demolish + 5)


func test_building_placed_on_villager_evacuates_and_blocks_route() -> void:
	var builder: VillagerData = _get_villager_by_job(ValdornConstants.JobType.BUILDER)
	assert_true(builder != null)
	var origin: Vector2i = _find_open_cottage_origin()
	assert_ne(origin, Vector2i(-1, -1))

	# Case 1: building placed directly on villager cell evacuates immediately.
	builder.cell = origin
	builder.position = _world.cell_to_world_center(origin)
	var placed: BuildingInstance = _buildings.place_building(ValdornConstants.BuildingType.COTTAGE, origin, true, false)
	assert_true(placed != null)
	assert_false(_villagers.pathfinding.is_solid(builder.cell), "Villager must be evacuated off newly solid cell")
	assert_ne(builder.cell, origin)

	# Case 2: building placed across an active route clears the path and prevents entering solid cells.
	var route_start: Vector2i = origin + Vector2i(-2, 4)
	var blocker_origin: Vector2i = origin + Vector2i(0, 4)
	var route_end: Vector2i = origin + Vector2i(3, 4)
	for dx: int in range(-2, 5):
		for dy: int in range(3, 6):
			_clear_grass_cell(origin + Vector2i(dx, dy))
	builder.cell = route_start
	builder.position = _world.cell_to_world_center(route_start)
	builder.clear_task()
	builder.state = VillagerData.State.WANDERING
	builder.path = [origin + Vector2i(-1, 4), blocker_origin, origin + Vector2i(1, 4), route_end]

	var blocker: BuildingInstance = _buildings.place_building(ValdornConstants.BuildingType.COTTAGE, blocker_origin, true, false)
	assert_true(blocker != null)
	assert_eq(builder.path.size(), 0, "Stale path intersecting newly placed building must be cleared")
	assert_false(_villagers.pathfinding.is_solid(builder.cell))


func test_unreachable_nearest_resource_and_site_falls_back_to_reachable() -> void:
	var builder: VillagerData = _get_villager_by_job(ValdornConstants.JobType.BUILDER)
	var woodcutter: VillagerData = _get_villager_by_job(ValdornConstants.JobType.WOODCUTTER)
	assert_true(builder != null and woodcutter != null)

	var keep: BuildingInstance = _buildings.get_nearest_building_of_types(
		Vector2i(_world.map_width / 2, _world.map_height / 2),
		[ValdornConstants.BuildingType.KEEP],
		true
	)
	var base: Vector2i = keep.origin + Vector2i(-10, -10)
	for dy: int in range(-3, 6):
		for dx: int in range(-3, 6):
			_clear_grass_cell(base + Vector2i(dx, dy))

	# Unreachable site surrounded by a ring of water tiles.
	var trapped_site_origin: Vector2i = base
	var trapped_site: BuildingInstance = _buildings.place_building(ValdornConstants.BuildingType.COTTAGE, trapped_site_origin, true, false)
	assert_true(trapped_site != null)
	for dy: int in range(-1, 3):
		for dx: int in range(-1, 3):
			if dx >= 0 and dx < 2 and dy >= 0 and dy < 2:
				continue
			var wall_cell: Vector2i = trapped_site_origin + Vector2i(dx, dy)
			_world.terrain_grid[wall_cell] = ValdornConstants.TerrainType.WATER
			_villagers.pathfinding.update_cell(wall_cell, _world, _buildings)

	var reachable_site_origin: Vector2i = base + Vector2i(4, 0)
	var reachable_site: BuildingInstance = _buildings.place_building(ValdornConstants.BuildingType.COTTAGE, reachable_site_origin, true, false)
	assert_true(reachable_site != null)

	var b_cell: Vector2i = base + Vector2i(-2, 0)
	builder.cell = b_cell
	builder.position = _world.cell_to_world_center(b_cell)
	builder.clear_task()
	_villagers.tick(0.05)
	assert_eq(builder.target_building_id, reachable_site.id, "Builder should skip unreachable site and pick reachable one")

	# Unreachable nearest forest surrounded by water.
	var trapped_tree: Vector2i = base + Vector2i(0, 4)
	_world.terrain_grid[trapped_tree] = ValdornConstants.TerrainType.FOREST
	_world.resource_grid[trapped_tree] = (ValdornConstants.TERRAIN_RESOURCES[ValdornConstants.TerrainType.FOREST] as Dictionary).duplicate()
	for offset: Vector2i in PathfindingGrid.NEIGHBORS_8:
		var wc: Vector2i = trapped_tree + offset
		_world.terrain_grid[wc] = ValdornConstants.TerrainType.WATER
		_villagers.pathfinding.update_cell(wc, _world, _buildings)

	var reachable_tree: Vector2i = base + Vector2i(3, 4)
	_world.terrain_grid[reachable_tree] = ValdornConstants.TerrainType.FOREST
	_world.resource_grid[reachable_tree] = (ValdornConstants.TERRAIN_RESOURCES[ValdornConstants.TerrainType.FOREST] as Dictionary).duplicate()
	_villagers.pathfinding.update_cell(reachable_tree, _world, _buildings)

	var wc_cell: Vector2i = base + Vector2i(-2, 4)
	woodcutter.cell = wc_cell
	woodcutter.position = _world.cell_to_world_center(wc_cell)
	woodcutter.clear_task()
	_villagers.tick(0.05)
	assert_ne(woodcutter.target_cell, trapped_tree, "Woodcutter must skip trapped forest cell")
	assert_eq(woodcutter.target_cell, reachable_tree, "Woodcutter should fall back to reachable forest cell")


func test_job_reassignment_preserves_and_delivers_carried_resources() -> void:
	var woodcutter: VillagerData = _get_villager_by_job(ValdornConstants.JobType.WOODCUTTER)
	assert_true(woodcutter != null)
	woodcutter.carry_type = ValdornConstants.ResourceType.WOOD
	woodcutter.carry_amount = 5
	var wood_before: int = _state.get_resource(ValdornConstants.ResourceType.WOOD)

	assert_true(_villagers.adjust_job_count(ValdornConstants.JobType.WOODCUTTER, -1))
	assert_true(_villagers.adjust_job_count(ValdornConstants.JobType.BUILDER, 1))
	assert_eq(woodcutter.carry_amount, 5, "Reassigning job must not drop carried goods")
	assert_eq(woodcutter.job, ValdornConstants.JobType.BUILDER)

	for _step: int in range(120):
		_villagers.tick(0.25)
		if _state.get_resource(ValdornConstants.ResourceType.WOOD) >= wood_before + 5:
			break
	assert_eq(_state.get_resource(ValdornConstants.ResourceType.WOOD), wood_before + 5)
	assert_eq(woodcutter.carry_amount, 0)


func test_resource_depletion_mid_harvest_and_pathfinding_unblock() -> void:
	var keep: BuildingInstance = _buildings.get_nearest_building_of_types(
		Vector2i(_world.map_width / 2, _world.map_height / 2),
		[ValdornConstants.BuildingType.KEEP],
		true
	)
	var stone_cell: Vector2i = keep.origin + Vector2i(0, 5)
	_world.terrain_grid[stone_cell] = ValdornConstants.TerrainType.STONE_DEPOSIT
	_world.resource_grid[stone_cell] = {
		"type": ValdornConstants.ResourceType.STONE,
		"amount": 5,
	}
	_villagers.pathfinding.update_cell(stone_cell, _world, _buildings)
	assert_true(_villagers.pathfinding.is_solid(stone_cell))

	var miner_a: VillagerData = _get_villager_by_job(ValdornConstants.JobType.MINER)
	var miner_b: VillagerData = _villagers.spawn_villager(ValdornConstants.JobType.MINER, stone_cell + Vector2i(1, 0))
	miner_a.cell = stone_cell + Vector2i(-1, 0)
	miner_a.position = _world.cell_to_world_center(miner_a.cell)
	miner_a.clear_task()
	miner_a.target_cell = stone_cell
	miner_a.state = VillagerData.State.WORKING
	miner_a.work_timer = 1.9

	miner_b.clear_task()
	miner_b.target_cell = stone_cell
	miner_b.state = VillagerData.State.WORKING
	miner_b.work_timer = 1.9

	_villagers.tick(0.2)
	assert_false(_world.resource_grid.has(stone_cell), "Stone deposit should be depleted")
	assert_false(_villagers.pathfinding.is_solid(stone_cell), "terrain_changed must unblock depleted stone cell")
	assert_eq(miner_a.carry_amount, 5)
	assert_eq(miner_b.carry_amount, 0)
	assert_eq(miner_b.target_cell, Vector2i(-1, -1))


func test_workplace_bonus_speeds_up_harvesting() -> void:
	var keep: BuildingInstance = _buildings.get_nearest_building_of_types(
		Vector2i(_world.map_width / 2, _world.map_height / 2),
		[ValdornConstants.BuildingType.KEEP],
		true
	)
	var tree_cell: Vector2i = keep.origin + Vector2i(0, 6)
	_clear_grass_cell(tree_cell)
	_world.terrain_grid[tree_cell] = ValdornConstants.TerrainType.FOREST
	_world.resource_grid[tree_cell] = {
		"type": ValdornConstants.ResourceType.WOOD,
		"amount": 15,
	}
	_villagers.pathfinding.update_cell(tree_cell, _world, _buildings)

	var woodcutter: VillagerData = _get_villager_by_job(ValdornConstants.JobType.WOODCUTTER)
	woodcutter.cell = tree_cell + Vector2i(-1, 0)
	woodcutter.position = _world.cell_to_world_center(woodcutter.cell)
	woodcutter.clear_task()
	woodcutter.target_cell = tree_cell
	woodcutter.state = VillagerData.State.WORKING
	woodcutter.work_timer = 0.0

	# Without workplace building: 1.6 < HARVEST_DURATION (2.0).
	_villagers.tick(1.6)
	assert_eq(woodcutter.carry_amount, 0, "Should not finish harvesting in 1.6s without workplace bonus")
	assert_eq(woodcutter.state, VillagerData.State.WORKING)

	# With constructed Woodcutter hut: 1.6 * 1.35 = 2.16 >= 2.0.
	var hut_origin: Vector2i = _find_open_cottage_origin()
	var hut: BuildingInstance = _buildings.place_building(ValdornConstants.BuildingType.WOODCUTTER, hut_origin, true, true)
	assert_true(hut != null)
	woodcutter.work_timer = 0.0
	_villagers.tick(1.6)
	assert_eq(woodcutter.carry_amount, 5, "Workplace bonus should complete harvest in 1.6s")


func test_storage_capacity_cap_clamps_deposits_and_resumes_after_expansion() -> void:
	# Starting total is 140; add 57 Wood to reach 197/200.
	_state.add_resource(ValdornConstants.ResourceType.WOOD, 57)
	assert_eq(_state.get_total_resources(), 197)
	assert_eq(_buildings.get_storage_capacity(), 200)

	var keep: BuildingInstance = _buildings.get_nearest_building_of_types(
		Vector2i(_world.map_width / 2, _world.map_height / 2),
		[ValdornConstants.BuildingType.KEEP],
		true
	)
	var hauler: VillagerData = _get_villager_by_job(ValdornConstants.JobType.WOODCUTTER)
	hauler.cell = keep.origin + Vector2i(0, -1)
	hauler.position = _world.cell_to_world_center(hauler.cell)
	hauler.clear_task()
	hauler.carry_type = ValdornConstants.ResourceType.WOOD
	hauler.carry_amount = 5

	_villagers.tick(0.05)
	assert_eq(_state.get_total_resources(), 200, "Deposit must clamp at storage cap")
	assert_eq(hauler.carry_amount, 2, "Surplus must remain carried until capacity grows")
	assert_eq(hauler.get_action_label(), "Holding 2 Wood")

	# Expand storage with a completed Storage building (+150 cap -> 350).
	var storage_origin: Vector2i = keep.origin + Vector2i(5, 0)
	for dy: int in range(0, 2):
		for dx: int in range(0, 2):
			_clear_grass_cell(storage_origin + Vector2i(dx, dy))
	var storage: BuildingInstance = _buildings.place_building(ValdornConstants.BuildingType.STORAGE, storage_origin, true, true)
	assert_true(storage != null)
	assert_eq(_buildings.get_storage_capacity(), 350)

	_villagers.tick(0.05)
	assert_eq(_state.get_total_resources(), 202, "Remaining carried surplus should deposit after storage expansion")
	assert_eq(hauler.carry_amount, 0)


func test_adjust_job_count_multi_delta_and_idle_priority() -> void:
	var keep: BuildingInstance = _buildings.get_nearest_building_of_types(
		Vector2i(_world.map_width / 2, _world.map_height / 2),
		[ValdornConstants.BuildingType.KEEP],
		true
	)
	var b_working: VillagerData = _get_villager_by_job(ValdornConstants.JobType.BUILDER)
	b_working.state = VillagerData.State.WORKING
	var b_wandering: VillagerData = _villagers.spawn_villager(ValdornConstants.JobType.BUILDER, keep.origin + Vector2i(-1, 0))
	b_wandering.state = VillagerData.State.WANDERING
	var b_idle: VillagerData = _villagers.spawn_villager(ValdornConstants.JobType.BUILDER, keep.origin + Vector2i(-1, 1))
	b_idle.state = VillagerData.State.IDLE

	assert_true(_villagers.adjust_job_count(ValdornConstants.JobType.BUILDER, -2))
	assert_eq(b_idle.job, ValdornConstants.JobType.IDLE)
	assert_eq(b_wandering.job, ValdornConstants.JobType.IDLE)
	assert_eq(b_working.job, ValdornConstants.JobType.BUILDER, "Active WORKING builder should be unassigned last")

	# Multi-step assign (+2) converts both idle villagers at once.
	assert_true(_villagers.adjust_job_count(ValdornConstants.JobType.WOODCUTTER, 2))
	var counts: Dictionary = _villagers.get_job_counts()
	assert_eq(int(counts[ValdornConstants.JobType.IDLE]), 0)
	assert_eq(int(counts[ValdornConstants.JobType.WOODCUTTER]), 3)
