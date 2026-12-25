class_name VillagerManager
extends Node2D

## Autonomous villager simulation, job assignment, A* navigation, construction, and resource hauling.

signal population_changed(pop: int, housing_cap: int)
signal jobs_changed(counts: Dictionary)

const VILLAGERS_ATLAS: Texture2D = preload("res://assets/sprites/villagers_atlas.png")

const BASE_WALK_SPEED: float = 28.0
const BUILD_WORK_PER_SEC: float = 12.0
const HARVEST_DURATION: float = 2.0
const WORKPLACE_BONUS_MULT: float = 1.35
const CARRY_CAPACITY: int = 5
const ARRIVAL_INTERVAL: float = 12.0
const WANDER_IDLE_DELAY: float = 1.8
const TASK_RETRY_COOLDOWN: float = 0.75
const MAX_TASK_CANDIDATES: int = 12

const CRAFT_DURATION: float = 2.5
const FARM_PLANT_DURATION: float = 2.0
const FARM_HARVEST_DURATION: float = 1.8
const FARM_TEND_DURATION: float = 2.0
const FARM_TEND_GROWTH: float = 0.12
const FARM_HARVEST_YIELD: int = 20

const WOODSHED_WOOD_IN: int = 2
const WOODSHED_FIREWOOD_OUT: int = 4
const BAKERY_WHEAT_IN: int = 2
const BAKERY_BREAD_OUT: int = 4

const ASSIGNABLE_JOBS: Array[ValdornConstants.JobType] = [
	ValdornConstants.JobType.BUILDER,
	ValdornConstants.JobType.WOODCUTTER,
	ValdornConstants.JobType.WOODSPLITTER,
	ValdornConstants.JobType.MINER,
	ValdornConstants.JobType.GATHERER,
	ValdornConstants.JobType.FARMER,
	ValdornConstants.JobType.BAKER,
]

const STARTING_JOBS: Array[ValdornConstants.JobType] = [
	ValdornConstants.JobType.BUILDER,
	ValdornConstants.JobType.WOODCUTTER,
	ValdornConstants.JobType.MINER,
	ValdornConstants.JobType.GATHERER,
]

const NAMES: PackedStringArray = [
	"Alden", "Bram", "Cedric", "Eda", "Freya", "Garrick", "Hilda", "Ivo",
	"Maren", "Orik", "Rowan", "Soren", "Tove", "Willa", "Berta", "Finn",
]

var world_map: WorldMap
var building_manager: BuildingManager
var game_state: Node
var pathfinding: PathfindingGrid = PathfindingGrid.new()

var villagers: Dictionary[int, VillagerData] = {}
var _sprites: Dictionary[int, Sprite2D] = {}
var _badge_overlay: Node2D
var _next_id: int = 1
var _spawn_rr_index: int = 0
var _arrival_timer: float = 0.0
var _rng: RandomNumberGenerator = RandomNumberGenerator.new()


func _ready() -> void:
	z_index = ValdornConstants.Z_VILLAGERS
	_rng.seed = 2026
	if _badge_overlay == null:
		_badge_overlay = Node2D.new()
		_badge_overlay.name = "BadgeOverlay"
		# Relative to Z_VILLAGERS so badges always render above child villager sprites.
		_badge_overlay.z_index = 1
		_badge_overlay.draw.connect(_draw_carry_badges)
		add_child(_badge_overlay)


func initialize(p_world_map: WorldMap, p_building_manager: BuildingManager, p_game_state: Node) -> void:
	_disconnect_signals()
	world_map = p_world_map
	building_manager = p_building_manager
	game_state = p_game_state
	pathfinding.rebuild(world_map, building_manager)

	if world_map != null:
		world_map.terrain_changed.connect(_on_terrain_changed)
	if building_manager != null:
		building_manager.building_placed.connect(_on_building_event)
		building_manager.building_removed.connect(_on_building_event)
		building_manager.building_completed.connect(_on_building_event)
		building_manager.village_stats_changed.connect(_on_village_stats_changed)


func _disconnect_signals() -> void:
	if world_map != null and world_map.terrain_changed.is_connected(_on_terrain_changed):
		world_map.terrain_changed.disconnect(_on_terrain_changed)
	if building_manager != null:
		if building_manager.building_placed.is_connected(_on_building_event):
			building_manager.building_placed.disconnect(_on_building_event)
		if building_manager.building_removed.is_connected(_on_building_event):
			building_manager.building_removed.disconnect(_on_building_event)
		if building_manager.building_completed.is_connected(_on_building_event):
			building_manager.building_completed.disconnect(_on_building_event)
		if building_manager.village_stats_changed.is_connected(_on_village_stats_changed):
			building_manager.village_stats_changed.disconnect(_on_village_stats_changed)


func _on_terrain_changed(cell: Vector2i, _new_terrain: ValdornConstants.TerrainType) -> void:
	pathfinding.update_cell(cell, world_map, building_manager)
	for v: VillagerData in villagers.values():
		if pathfinding.is_solid(v.cell):
			_evacuate_villager(v)
		elif v.state == VillagerData.State.IDLE or v.state == VillagerData.State.WANDERING:
			v.retry_timer = 0.0


func _on_building_event(building: BuildingInstance) -> void:
	if building == null:
		return
	for cell: Vector2i in building.get_occupied_cells():
		pathfinding.update_cell(cell, world_map, building_manager)
	for v: VillagerData in villagers.values():
		if pathfinding.is_solid(v.cell):
			_evacuate_villager(v)
		elif _path_has_solid_cell(v.path):
			v.clear_task()
		elif v.state == VillagerData.State.IDLE or v.state == VillagerData.State.WANDERING:
			v.retry_timer = 0.0


func _on_village_stats_changed(housing_cap: int, _storage_cap: int) -> void:
	population_changed.emit(villagers.size(), housing_cap)


func clear_all() -> void:
	for sprite: Sprite2D in _sprites.values():
		if sprite != null:
			if sprite.get_parent() != null:
				sprite.get_parent().remove_child(sprite)
			sprite.free()
	_sprites.clear()
	villagers.clear()
	_next_id = 1
	_spawn_rr_index = 0
	_arrival_timer = 0.0
	_rng.seed = 2026
	_refresh_badge_overlay()
	var cap: int = building_manager.get_housing_capacity() if building_manager != null else 0
	population_changed.emit(0, cap)
	jobs_changed.emit(get_job_counts())


func spawn_starting_villagers() -> void:
	if world_map == null or building_manager == null:
		return
	pathfinding.rebuild(world_map, building_manager)
	var spawn_cells: Array[Vector2i] = _get_keep_adjacent_cells()
	if spawn_cells.is_empty():
		var center := Vector2i(world_map.map_width / 2, world_map.map_height / 2)
		spawn_cells.append(_find_nearest_walkable_cell(center))

	for job: ValdornConstants.JobType in STARTING_JOBS:
		var cell: Vector2i = spawn_cells[_spawn_rr_index % spawn_cells.size()]
		_spawn_rr_index += 1
		spawn_villager(job, cell)


func spawn_villager(job: ValdornConstants.JobType, spawn_cell: Vector2i) -> VillagerData:
	if world_map == null:
		return null
	var pos: Vector2 = world_map.cell_to_world_center(spawn_cell)
	var v_name: String = NAMES[(_next_id - 1) % NAMES.size()]
	var v := VillagerData.new(_next_id, v_name, job, spawn_cell, pos)
	_next_id += 1
	villagers[v.id] = v

	var sprite := Sprite2D.new()
	sprite.centered = true
	sprite.position = pos.round()
	sprite.texture = _make_villager_texture(v.job, 0)
	add_child(sprite)
	_sprites[v.id] = sprite

	var cap: int = building_manager.get_housing_capacity() if building_manager != null else 0
	population_changed.emit(villagers.size(), cap)
	jobs_changed.emit(get_job_counts())
	return v


func adjust_job_count(job: ValdornConstants.JobType, delta: int) -> bool:
	if not ASSIGNABLE_JOBS.has(job) or delta == 0:
		return false

	var changed: bool = false
	var steps: int = absi(delta)
	var source_job: ValdornConstants.JobType = ValdornConstants.JobType.IDLE if delta > 0 else job
	var dest_job: ValdornConstants.JobType = job if delta > 0 else ValdornConstants.JobType.IDLE

	for _i: int in range(steps):
		var target: VillagerData = _pick_villager_for_job_change(source_job)
		if target == null:
			break
		target.job = dest_job
		target.clear_task()
		_update_sprite(target)
		changed = true

	if not changed:
		return false
	jobs_changed.emit(get_job_counts())
	return true


func _pick_villager_for_job_change(source_job: ValdornConstants.JobType) -> VillagerData:
	var best: VillagerData = null
	var best_score: int = 9999
	for v: VillagerData in villagers.values():
		if v.job != source_job:
			continue
		var score: int = 0
		if v.carry_amount > 0 and v.carry_type >= 0:
			score += 10
		match v.state:
			VillagerData.State.IDLE:
				score += 0
			VillagerData.State.WANDERING:
				score += 1
			VillagerData.State.MOVING_TO_WORK:
				score += 2
			VillagerData.State.WORKING:
				score += 3
			VillagerData.State.MOVING_TO_STORAGE:
				score += 4
		if score < best_score:
			best_score = score
			best = v
	return best


func get_population() -> int:
	return villagers.size()


func get_job_counts() -> Dictionary:
	var counts: Dictionary = {
		ValdornConstants.JobType.IDLE: 0,
		ValdornConstants.JobType.BUILDER: 0,
		ValdornConstants.JobType.WOODCUTTER: 0,
		ValdornConstants.JobType.WOODSPLITTER: 0,
		ValdornConstants.JobType.MINER: 0,
		ValdornConstants.JobType.GATHERER: 0,
		ValdornConstants.JobType.FARMER: 0,
		ValdornConstants.JobType.BAKER: 0,
	}
	for v: VillagerData in villagers.values():
		counts[v.job] = int(counts.get(v.job, 0)) + 1
	return counts


func get_villagers_at_cell(cell: Vector2i) -> Array[VillagerData]:
	var result: Array[VillagerData] = []
	for v: VillagerData in villagers.values():
		if v.cell == cell:
			result.append(v)
	return result


func _process(delta: float) -> void:
	if game_state == null or game_state.is_paused:
		return
	tick(delta * game_state.time_scale)


func tick(delta: float) -> void:
	if delta <= 0.0 or world_map == null or building_manager == null:
		return

	# Attract new settlers when open housing capacity and food exist.
	var cap: int = building_manager.get_housing_capacity()
	var has_food: bool = game_state == null or int(game_state.get_total_food_meals()) > 0
	if villagers.size() < cap and has_food:
		_arrival_timer += delta
		if _arrival_timer >= ARRIVAL_INTERVAL:
			_arrival_timer = 0.0
			var spawn_cells: Array[Vector2i] = _get_keep_adjacent_cells()
			if not spawn_cells.is_empty():
				var cell: Vector2i = spawn_cells[_spawn_rr_index % spawn_cells.size()]
				_spawn_rr_index += 1
				spawn_villager(ValdornConstants.JobType.IDLE, cell)
	else:
		_arrival_timer = 0.0

	for v: VillagerData in villagers.values():
		_step_villager(v, delta)
		_update_sprite(v)

	_refresh_badge_overlay()


func _step_villager(v: VillagerData, delta: float) -> void:
	v.retry_timer = maxf(0.0, v.retry_timer - delta)
	if pathfinding.is_solid(v.cell):
		_evacuate_villager(v)

	match v.state:
		VillagerData.State.IDLE:
			_handle_idle(v, delta)
		VillagerData.State.MOVING_TO_WORK:
			_handle_moving_to_work(v, delta)
		VillagerData.State.WORKING:
			_handle_working(v, delta)
		VillagerData.State.MOVING_TO_STORAGE:
			_handle_moving_to_storage(v, delta)
		VillagerData.State.WANDERING:
			_handle_wandering(v, delta)


func _handle_idle(v: VillagerData, delta: float) -> void:
	if v.carry_amount > 0 and v.carry_type >= 0:
		if v.retry_timer <= 0.0:
			if _assign_storage_delivery(v):
				return
			v.retry_timer = TASK_RETRY_COOLDOWN
		v.idle_timer += delta
		if v.idle_timer >= WANDER_IDLE_DELAY:
			v.idle_timer = 0.0
			_start_wander(v)
		return

	if v.retry_timer <= 0.0:
		if _try_assign_job_task(v):
			return
		v.retry_timer = TASK_RETRY_COOLDOWN

	v.idle_timer += delta
	if v.idle_timer >= WANDER_IDLE_DELAY:
		v.idle_timer = 0.0
		_start_wander(v)


func _try_assign_job_task(v: VillagerData) -> bool:
	match v.job:
		ValdornConstants.JobType.BUILDER:
			return _assign_builder_task(v)
		ValdornConstants.JobType.WOODCUTTER:
			return _assign_resource_task(v, ValdornConstants.TerrainType.FOREST)
		ValdornConstants.JobType.WOODSPLITTER:
			return _assign_workshop_task(
				v,
				ValdornConstants.BuildingType.WOODSHED,
				ValdornConstants.ResourceType.WOOD,
				WOODSHED_WOOD_IN
			)
		ValdornConstants.JobType.MINER:
			return _assign_resource_task(v, ValdornConstants.TerrainType.STONE_DEPOSIT)
		ValdornConstants.JobType.GATHERER:
			return _assign_resource_task(v, ValdornConstants.TerrainType.BERRY_BUSH)
		ValdornConstants.JobType.FARMER:
			return _assign_farmer_task(v)
		ValdornConstants.JobType.BAKER:
			return _assign_workshop_task(
				v,
				ValdornConstants.BuildingType.BAKERY,
				ValdornConstants.ResourceType.WHEAT,
				BAKERY_WHEAT_IN
			)
		_:
			return false


func _assign_workshop_task(
	v: VillagerData,
	b_type: ValdornConstants.BuildingType,
	input_res: ValdornConstants.ResourceType,
	input_amt: int
) -> bool:
	if game_state == null or int(game_state.get_resource(input_res)) < input_amt:
		return false
	var workshops: Array[BuildingInstance] = building_manager.get_buildings_of_type(b_type, true)
	if workshops.is_empty():
		return false
	workshops.sort_custom(func(a: BuildingInstance, b: BuildingInstance) -> bool:
		return Vector2(a.origin - v.cell).length_squared() < Vector2(b.origin - v.cell).length_squared()
	)
	for shop: BuildingInstance in workshops:
		var occ: Array[Vector2i] = shop.get_occupied_cells()
		if pathfinding.is_adjacent_to_any(v.cell, occ):
			v.target_building_id = shop.id
			v.state = VillagerData.State.WORKING
			v.work_timer = 0.0
			return true
		var route: Array[Vector2i] = pathfinding.find_path_to_adjacent(v.cell, occ)
		if not route.is_empty():
			v.target_building_id = shop.id
			v.path = route
			v.state = VillagerData.State.MOVING_TO_WORK
			v.work_timer = 0.0
			return true
	return false


func _assign_farmer_task(v: VillagerData) -> bool:
	var season: ValdornConstants.Season = game_state.season if game_state != null else ValdornConstants.Season.SPRING
	if season == ValdornConstants.Season.WINTER:
		return false
	var farms: Array[BuildingInstance] = building_manager.get_buildings_of_type(ValdornConstants.BuildingType.FARM, true)
	if farms.is_empty():
		return false

	# Priority 1: Ripe wheat ready to harvest (Spring, Summer, Autumn).
	var ripe_farms: Array[BuildingInstance] = []
	var fallow_farms: Array[BuildingInstance] = []
	var growing_farms: Array[BuildingInstance] = []
	for farm: BuildingInstance in farms:
		if farm.crop_stage == BuildingInstance.CropStage.RIPE and farm.crop_yield > 0:
			ripe_farms.append(farm)
		elif season != ValdornConstants.Season.AUTUMN:
			if farm.crop_stage == BuildingInstance.CropStage.FALLOW:
				fallow_farms.append(farm)
			elif farm.crop_stage == BuildingInstance.CropStage.PLANTED or farm.crop_stage == BuildingInstance.CropStage.GROWING:
				growing_farms.append(farm)

	for group: Array[BuildingInstance] in [ripe_farms, fallow_farms, growing_farms]:
		if group.is_empty():
			continue
		group.sort_custom(func(a: BuildingInstance, b: BuildingInstance) -> bool:
			return Vector2(a.origin - v.cell).length_squared() < Vector2(b.origin - v.cell).length_squared()
		)
		for farm: BuildingInstance in group:
			var occ: Array[Vector2i] = farm.get_occupied_cells()
			if occ.has(v.cell) or pathfinding.is_adjacent_to_any(v.cell, occ):
				v.target_building_id = farm.id
				v.state = VillagerData.State.WORKING
				v.work_timer = 0.0
				return true
			var route: Array[Vector2i] = pathfinding.find_path_to_adjacent(v.cell, occ)
			if not route.is_empty():
				v.target_building_id = farm.id
				v.path = route
				v.state = VillagerData.State.MOVING_TO_WORK
				v.work_timer = 0.0
				return true
	return false


func _assign_builder_task(v: VillagerData) -> bool:
	var sites: Array[BuildingInstance] = building_manager.get_unfinished_buildings()
	if sites.is_empty():
		return false
	sites.sort_custom(func(a: BuildingInstance, b: BuildingInstance) -> bool:
		return Vector2(a.origin - v.cell).length_squared() < Vector2(b.origin - v.cell).length_squared()
	)
	for site: BuildingInstance in sites:
		var occ: Array[Vector2i] = site.get_occupied_cells()
		if pathfinding.is_adjacent_to_any(v.cell, occ):
			v.target_building_id = site.id
			v.state = VillagerData.State.WORKING
			v.work_timer = 0.0
			return true
		var route: Array[Vector2i] = pathfinding.find_path_to_adjacent(v.cell, occ)
		if not route.is_empty():
			v.target_building_id = site.id
			v.path = route
			v.state = VillagerData.State.MOVING_TO_WORK
			v.work_timer = 0.0
			return true
	return false


func _assign_resource_task(v: VillagerData, terrain: ValdornConstants.TerrainType) -> bool:
	var candidates: Array[Vector2i] = world_map.find_nearest_resource_cells(
		v.cell,
		terrain,
		MAX_TASK_CANDIDATES,
		-1
	)
	for target: Vector2i in candidates:
		var target_list: Array[Vector2i] = [target]
		if pathfinding.is_adjacent_to_any(v.cell, target_list) or v.cell == target:
			v.target_cell = target
			v.work_timer = 0.0
			v.state = VillagerData.State.WORKING
			return true
		var route: Array[Vector2i] = pathfinding.find_path_to_adjacent(v.cell, target_list)
		if not route.is_empty():
			v.target_cell = target
			v.work_timer = 0.0
			v.path = route
			v.state = VillagerData.State.MOVING_TO_WORK
			return true
	return false


func _handle_moving_to_work(v: VillagerData, delta: float) -> void:
	if v.job == ValdornConstants.JobType.BUILDER:
		if not building_manager.buildings.has(v.target_building_id) or building_manager.buildings[v.target_building_id].is_constructed:
			v.clear_task()
			return
	elif v.job == ValdornConstants.JobType.FARMER:
		var season: ValdornConstants.Season = game_state.season if game_state != null else ValdornConstants.Season.SPRING
		if season == ValdornConstants.Season.WINTER or not building_manager.buildings.has(v.target_building_id):
			v.clear_task()
			return
		var farm: BuildingInstance = building_manager.buildings[v.target_building_id]
		if not farm.is_constructed or (season == ValdornConstants.Season.AUTUMN and farm.crop_stage != BuildingInstance.CropStage.RIPE):
			v.clear_task()
			return
	elif v.job == ValdornConstants.JobType.WOODSPLITTER:
		if not building_manager.buildings.has(v.target_building_id) or not building_manager.buildings[v.target_building_id].is_constructed:
			v.clear_task()
			return
		if game_state == null or int(game_state.get_resource(ValdornConstants.ResourceType.WOOD)) < WOODSHED_WOOD_IN:
			v.clear_task()
			return
	elif v.job == ValdornConstants.JobType.BAKER:
		if not building_manager.buildings.has(v.target_building_id) or not building_manager.buildings[v.target_building_id].is_constructed:
			v.clear_task()
			return
		if game_state == null or int(game_state.get_resource(ValdornConstants.ResourceType.WHEAT)) < BAKERY_WHEAT_IN:
			v.clear_task()
			return
	elif not world_map.resource_grid.has(v.target_cell):
		v.clear_task()
		return

	if _advance_along_path(v, delta):
		v.state = VillagerData.State.WORKING
		v.work_timer = 0.0


func _handle_working(v: VillagerData, delta: float) -> void:
	v.anim_time += delta * 6.0
	var eff: float = v.get_work_efficiency()

	if v.job == ValdornConstants.JobType.BUILDER:
		if not building_manager.buildings.has(v.target_building_id):
			v.clear_task()
			return
		var site: BuildingInstance = building_manager.buildings[v.target_building_id]
		if site.is_constructed:
			v.clear_task()
			return
		var done: bool = building_manager.advance_construction(site.id, BUILD_WORK_PER_SEC * eff * delta)
		if done:
			v.clear_task()
		return

	if v.job == ValdornConstants.JobType.FARMER:
		_handle_farmer_work(v, delta * eff)
		return

	if v.job == ValdornConstants.JobType.WOODSPLITTER:
		_handle_workshop_work(
			v,
			delta * eff,
			ValdornConstants.ResourceType.WOOD,
			WOODSHED_WOOD_IN,
			ValdornConstants.ResourceType.FIREWOOD,
			WOODSHED_FIREWOOD_OUT
		)
		return

	if v.job == ValdornConstants.JobType.BAKER:
		_handle_workshop_work(
			v,
			delta * eff,
			ValdornConstants.ResourceType.WHEAT,
			BAKERY_WHEAT_IN,
			ValdornConstants.ResourceType.BREAD,
			BAKERY_BREAD_OUT
		)
		return

	# Harvester working loop
	if not world_map.resource_grid.has(v.target_cell):
		v.clear_task()
		return

	var bonus: float = WORKPLACE_BONUS_MULT if _has_matching_workplace(v.job) else 1.0
	v.work_timer += delta * bonus * eff
	if v.work_timer >= HARVEST_DURATION:
		var taken: Dictionary = world_map.harvest_resource(v.target_cell, CARRY_CAPACITY)
		if taken.is_empty():
			v.clear_task()
			return
		v.carry_type = int(taken["type"])
		v.carry_amount = int(taken["amount"])
		v.work_timer = 0.0
		v.target_cell = Vector2i(-1, -1)
		if not _assign_storage_delivery(v):
			# Keep carried goods in hand until storage becomes reachable or has free capacity.
			v.clear_task()
			v.retry_timer = TASK_RETRY_COOLDOWN


func _handle_farmer_work(v: VillagerData, eff_delta: float) -> void:
	var season: ValdornConstants.Season = game_state.season if game_state != null else ValdornConstants.Season.SPRING
	if season == ValdornConstants.Season.WINTER or not building_manager.buildings.has(v.target_building_id):
		v.clear_task()
		return
	var farm: BuildingInstance = building_manager.buildings[v.target_building_id]
	if not farm.is_constructed:
		v.clear_task()
		return

	if farm.crop_stage == BuildingInstance.CropStage.RIPE and farm.crop_yield > 0:
		v.work_timer += eff_delta
		if v.work_timer >= FARM_HARVEST_DURATION:
			var taken: int = farm.harvest_crop(CARRY_CAPACITY)
			building_manager.refresh_building_sprite(farm.id)
			if taken <= 0:
				v.clear_task()
				return
			v.carry_type = int(ValdornConstants.ResourceType.WHEAT)
			v.carry_amount = taken
			v.work_timer = 0.0
			v.target_building_id = -1
			if not _assign_storage_delivery(v):
				v.clear_task()
				v.retry_timer = TASK_RETRY_COOLDOWN
		return

	if season == ValdornConstants.Season.AUTUMN:
		v.clear_task()
		return

	if farm.crop_stage == BuildingInstance.CropStage.FALLOW:
		v.work_timer += eff_delta
		if v.work_timer >= FARM_PLANT_DURATION:
			farm.plant_crop()
			building_manager.refresh_building_sprite(farm.id)
			v.clear_task()
		return

	if farm.crop_stage == BuildingInstance.CropStage.PLANTED or farm.crop_stage == BuildingInstance.CropStage.GROWING:
		v.work_timer += eff_delta
		if v.work_timer >= FARM_TEND_DURATION:
			v.work_timer = 0.0
			if farm.grow_crop(FARM_TEND_GROWTH, FARM_HARVEST_YIELD):
				building_manager.refresh_building_sprite(farm.id)
		return

	v.clear_task()


func _handle_workshop_work(
	v: VillagerData,
	eff_delta: float,
	input_res: ValdornConstants.ResourceType,
	input_amt: int,
	output_res: ValdornConstants.ResourceType,
	output_amt: int
) -> void:
	if not building_manager.buildings.has(v.target_building_id) or not building_manager.buildings[v.target_building_id].is_constructed:
		v.clear_task()
		return
	if game_state == null or int(game_state.get_resource(input_res)) < input_amt:
		v.clear_task()
		return
	v.work_timer += eff_delta
	if v.work_timer >= CRAFT_DURATION:
		if not game_state.spend({ input_res: input_amt }):
			v.clear_task()
			return
		v.carry_type = int(output_res)
		v.carry_amount = output_amt
		v.work_timer = 0.0
		v.target_building_id = -1
		if not _assign_storage_delivery(v):
			v.clear_task()
			v.retry_timer = TASK_RETRY_COOLDOWN


func _get_free_storage_space() -> int:
	if game_state == null or building_manager == null:
		return 0
	return maxi(0, building_manager.get_storage_capacity() - int(game_state.get_total_resources()))


func _assign_storage_delivery(v: VillagerData) -> bool:
	if v.carry_amount <= 0 or v.carry_type < 0:
		return false
	if _get_free_storage_space() <= 0:
		return false

	var storages: Array[BuildingInstance] = building_manager.get_storage_buildings()
	if storages.is_empty():
		return false
	storages.sort_custom(func(a: BuildingInstance, b: BuildingInstance) -> bool:
		var center_a := Vector2(a.origin) + Vector2(a.footprint) * 0.5
		var center_b := Vector2(b.origin) + Vector2(b.footprint) * 0.5
		return (center_a - Vector2(v.cell)).length_squared() < (center_b - Vector2(v.cell)).length_squared()
	)

	for storage: BuildingInstance in storages:
		var occ: Array[Vector2i] = storage.get_occupied_cells()
		if pathfinding.is_adjacent_to_any(v.cell, occ):
			v.target_building_id = storage.id
			_deposit_carried(v)
			return true
		var route: Array[Vector2i] = pathfinding.find_path_to_adjacent(v.cell, occ)
		if not route.is_empty():
			v.target_building_id = storage.id
			v.path = route
			v.state = VillagerData.State.MOVING_TO_STORAGE
			return true

	return false


func _handle_moving_to_storage(v: VillagerData, delta: float) -> void:
	if not building_manager.buildings.has(v.target_building_id) or not building_manager.buildings[v.target_building_id].is_constructed:
		v.clear_task()
		if not _assign_storage_delivery(v):
			v.retry_timer = TASK_RETRY_COOLDOWN
		return

	if _advance_along_path(v, delta):
		if not building_manager.buildings.has(v.target_building_id):
			v.clear_task()
			return
		var target_storage: BuildingInstance = building_manager.buildings[v.target_building_id]
		if pathfinding.is_adjacent_to_any(v.cell, target_storage.get_occupied_cells()):
			_deposit_carried(v)
		else:
			v.clear_task()


func _deposit_carried(v: VillagerData) -> void:
	if game_state != null and v.carry_amount > 0 and v.carry_type >= 0:
		var cap: int = building_manager.get_storage_capacity() if building_manager != null else 0
		var accepted: int = int(game_state.add_resource_capped(v.carry_type as ValdornConstants.ResourceType, v.carry_amount, cap))
		v.carry_amount -= accepted

	if v.carry_amount <= 0:
		v.carry_type = -1
		v.carry_amount = 0
		v.clear_task()
	else:
		v.clear_task()
		v.retry_timer = TASK_RETRY_COOLDOWN


func _handle_wandering(v: VillagerData, delta: float) -> void:
	if v.carry_amount > 0 and v.carry_type >= 0:
		if v.retry_timer <= 0.0:
			if _assign_storage_delivery(v):
				return
			v.retry_timer = TASK_RETRY_COOLDOWN
	elif v.job != ValdornConstants.JobType.IDLE and v.retry_timer <= 0.0:
		if _try_assign_job_task(v):
			return
		v.retry_timer = TASK_RETRY_COOLDOWN

	if _advance_along_path(v, delta):
		v.clear_task()


func _start_wander(v: VillagerData) -> void:
	var keep: BuildingInstance = building_manager.get_nearest_building_of_types(
		v.cell,
		[ValdornConstants.BuildingType.KEEP],
		true
	)
	var anchor: Vector2i = keep.origin + Vector2i(1, 1) if keep != null else v.cell
	for _attempt: int in range(6):
		var dest := anchor + Vector2i(_rng.randi_range(-4, 4), _rng.randi_range(-4, 4))
		if dest == v.cell or pathfinding.is_solid(dest):
			continue
		var route: Array[Vector2i] = pathfinding.find_path(v.cell, dest)
		if not route.is_empty():
			v.path = route
			v.state = VillagerData.State.WANDERING
			return


func _path_has_solid_cell(path: Array[Vector2i]) -> bool:
	for step_cell: Vector2i in path:
		if pathfinding.is_solid(step_cell):
			return true
	return false


func _find_nearest_walkable_cell(origin: Vector2i) -> Vector2i:
	if not pathfinding.is_solid(origin):
		return origin
	var max_radius: int = maxi(world_map.map_width, world_map.map_height)
	for radius: int in range(1, max_radius + 1):
		var best_cell := Vector2i(-1, -1)
		var best_dist_sq: int = 999999
		for dy: int in range(-radius, radius + 1):
			for dx: int in range(-radius, radius + 1):
				if abs(dx) != radius and abs(dy) != radius:
					continue
				var candidate := origin + Vector2i(dx, dy)
				if pathfinding.is_solid(candidate):
					continue
				var d_sq: int = dx * dx + dy * dy
				if d_sq < best_dist_sq:
					best_dist_sq = d_sq
					best_cell = candidate
		if best_cell != Vector2i(-1, -1):
			return best_cell
	return origin


func _evacuate_villager(v: VillagerData) -> void:
	var dest: Vector2i = _find_nearest_walkable_cell(v.cell)
	v.cell = dest
	v.position = world_map.cell_to_world_center(dest)
	v.clear_task()
	_update_sprite(v)


func _advance_along_path(v: VillagerData, delta: float) -> bool:
	if v.path.is_empty():
		return true
	var speed_mult: float = pathfinding.get_move_speed_multiplier(v.cell, building_manager) * v.get_work_efficiency()
	var speed: float = BASE_WALK_SPEED * speed_mult
	var remaining_move: float = speed * delta
	v.anim_time += delta * 7.5 * speed_mult

	while remaining_move > 0.0 and not v.path.is_empty():
		var next_cell: Vector2i = v.path[0]
		if pathfinding.is_solid(next_cell):
			v.clear_task()
			return false
		var target_pos: Vector2 = world_map.cell_to_world_center(next_cell)
		var to_target: Vector2 = target_pos - v.position
		var dist: float = to_target.length()
		if absf(to_target.x) > 0.1:
			v.facing_left = to_target.x < 0.0

		if dist <= remaining_move:
			v.position = target_pos
			v.cell = next_cell
			remaining_move -= dist
			v.path.remove_at(0)
		else:
			v.position += to_target.normalized() * remaining_move
			v.cell = world_map.world_to_cell(v.position)
			remaining_move = 0.0

	return v.path.is_empty()


func _has_matching_workplace(job: ValdornConstants.JobType) -> bool:
	match job:
		ValdornConstants.JobType.WOODCUTTER:
			return building_manager.has_constructed_building_of_type(ValdornConstants.BuildingType.WOODCUTTER)
		ValdornConstants.JobType.MINER:
			return building_manager.has_constructed_building_of_type(ValdornConstants.BuildingType.QUARRY)
		ValdornConstants.JobType.GATHERER:
			return building_manager.has_constructed_building_of_type(ValdornConstants.BuildingType.GATHERER)
		_:
			return false


func _get_keep_adjacent_cells() -> Array[Vector2i]:
	var cells: Array[Vector2i] = []
	var keep: BuildingInstance = building_manager.get_nearest_building_of_types(
		Vector2i(world_map.map_width / 2, world_map.map_height / 2),
		[ValdornConstants.BuildingType.KEEP],
		true
	)
	if keep == null:
		return cells
	var seen: Dictionary[Vector2i, bool] = {}

	# Pass 1: orthogonal neighbors around Keep footprint.
	var ortho_offsets: Array[Vector2i] = [
		Vector2i(0, 1), Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, -1),
	]
	for occ: Vector2i in keep.get_occupied_cells():
		for offset: Vector2i in ortho_offsets:
			var n: Vector2i = occ + offset
			if not seen.has(n) and not pathfinding.is_solid(n):
				seen[n] = true
				cells.append(n)
	if not cells.is_empty():
		return cells

	# Pass 2: diagonal neighbors around Keep footprint.
	for occ: Vector2i in keep.get_occupied_cells():
		for offset: Vector2i in PathfindingGrid.NEIGHBORS_8:
			var n: Vector2i = occ + offset
			if not seen.has(n) and not pathfinding.is_solid(n):
				seen[n] = true
				cells.append(n)
	if not cells.is_empty():
		return cells

	# Pass 3: outer expanding rings if every adjacent tile is blocked.
	var anchor: Vector2i = keep.origin + Vector2i(1, 1)
	for radius: int in range(2, 13):
		for dy: int in range(-radius, radius + 1):
			for dx: int in range(-radius, radius + 1):
				if abs(dx) != radius and abs(dy) != radius:
					continue
				var n: Vector2i = anchor + Vector2i(dx, dy)
				if not seen.has(n) and not pathfinding.is_solid(n):
					seen[n] = true
					cells.append(n)
		if not cells.is_empty():
			return cells

	return cells


func _job_to_row(job: ValdornConstants.JobType) -> int:
	match job:
		ValdornConstants.JobType.IDLE:
			return 0
		ValdornConstants.JobType.BUILDER:
			return 1
		ValdornConstants.JobType.WOODCUTTER:
			return 2
		ValdornConstants.JobType.MINER:
			return 3
		ValdornConstants.JobType.GATHERER:
			return 4
		ValdornConstants.JobType.FARMER:
			return 5
		ValdornConstants.JobType.BAKER:
			return 6
		ValdornConstants.JobType.WOODSPLITTER:
			return 7
		_:
			return 0


func _make_villager_texture(job: ValdornConstants.JobType, frame_col: int) -> AtlasTexture:
	var tex := AtlasTexture.new()
	tex.atlas = VILLAGERS_ATLAS
	tex.region = Rect2(float(frame_col * 16), float(_job_to_row(job) * 16), 16.0, 16.0)
	return tex


func _update_sprite(v: VillagerData) -> void:
	if not _sprites.has(v.id):
		return
	var sprite: Sprite2D = _sprites[v.id]
	sprite.position = v.position.round()
	sprite.flip_h = v.facing_left

	var frame_col: int = 0
	if v.state == VillagerData.State.MOVING_TO_WORK or v.state == VillagerData.State.MOVING_TO_STORAGE or v.state == VillagerData.State.WANDERING or v.state == VillagerData.State.WORKING:
		frame_col = 1 if (int(floor(v.anim_time)) % 2 == 0) else 2
	var target_region := Rect2(float(frame_col * 16), float(_job_to_row(v.job) * 16), 16.0, 16.0)
	var atlas_tex: AtlasTexture = sprite.texture as AtlasTexture
	if atlas_tex != null and atlas_tex.region != target_region:
		atlas_tex.region = target_region


func _refresh_badge_overlay() -> void:
	if _badge_overlay != null:
		_badge_overlay.queue_redraw()


func _draw_carry_badges() -> void:
	# Crisp carried-resource indicator badge rendered above villager sprites.
	for v: VillagerData in villagers.values():
		if v.carry_amount <= 0 or v.carry_type < 0:
			continue
		var badge_color := Color(0.62, 0.38, 0.20, 1.0)
		match v.carry_type:
			ValdornConstants.ResourceType.WOOD:
				badge_color = Color(0.68, 0.42, 0.22, 1.0)
			ValdornConstants.ResourceType.STONE:
				badge_color = Color(0.76, 0.78, 0.82, 1.0)
			ValdornConstants.ResourceType.FIREWOOD:
				badge_color = Color(0.96, 0.56, 0.20, 1.0)
			ValdornConstants.ResourceType.BERRIES:
				badge_color = Color(0.88, 0.24, 0.28, 1.0)
			ValdornConstants.ResourceType.WHEAT:
				badge_color = Color(0.94, 0.82, 0.28, 1.0)
			ValdornConstants.ResourceType.BREAD:
				badge_color = Color(0.88, 0.62, 0.28, 1.0)
		var p: Vector2 = v.position.round() + Vector2(-2.0, -11.0)
		_badge_overlay.draw_rect(Rect2(p - Vector2(1.0, 1.0), Vector2(6.0, 5.0)), Color(0.13, 0.11, 0.16, 0.92), true)
		_badge_overlay.draw_rect(Rect2(p, Vector2(4.0, 3.0)), badge_color, true)
