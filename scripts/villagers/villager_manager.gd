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

const ASSIGNABLE_JOBS: Array[ValdornConstants.JobType] = [
	ValdornConstants.JobType.BUILDER,
	ValdornConstants.JobType.WOODCUTTER,
	ValdornConstants.JobType.MINER,
	ValdornConstants.JobType.GATHERER,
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
var _next_id: int = 1
var _arrival_timer: float = 0.0
var _rng: RandomNumberGenerator = RandomNumberGenerator.new()


func _ready() -> void:
	z_index = ValdornConstants.Z_VILLAGERS
	_rng.seed = 2026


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


func _on_building_event(building: BuildingInstance) -> void:
	if building == null:
		return
	for cell: Vector2i in building.get_occupied_cells():
		pathfinding.update_cell(cell, world_map, building_manager)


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
	_arrival_timer = 0.0
	queue_redraw()
	var cap: int = building_manager.get_housing_capacity() if building_manager != null else 0
	population_changed.emit(0, cap)
	jobs_changed.emit(get_job_counts())


func spawn_starting_villagers() -> void:
	if world_map == null or building_manager == null:
		return
	pathfinding.rebuild(world_map, building_manager)
	var spawn_cells: Array[Vector2i] = _get_keep_adjacent_cells()
	if spawn_cells.is_empty():
		spawn_cells.append(Vector2i(world_map.map_width / 2, world_map.map_height / 2))

	for i: int in range(STARTING_JOBS.size()):
		var cell: Vector2i = spawn_cells[i % spawn_cells.size()]
		spawn_villager(STARTING_JOBS[i], cell)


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

	var target: VillagerData = null
	if delta > 0:
		for v: VillagerData in villagers.values():
			if v.job == ValdornConstants.JobType.IDLE:
				target = v
				break
		if target == null:
			return false
		target.job = job
	else:
		for v: VillagerData in villagers.values():
			if v.job == job:
				target = v
				break
		if target == null:
			return false
		target.job = ValdornConstants.JobType.IDLE

	target.clear_task()
	_update_sprite(target)
	jobs_changed.emit(get_job_counts())
	return true


func get_population() -> int:
	return villagers.size()


func get_job_counts() -> Dictionary:
	var counts: Dictionary = {
		ValdornConstants.JobType.IDLE: 0,
		ValdornConstants.JobType.BUILDER: 0,
		ValdornConstants.JobType.WOODCUTTER: 0,
		ValdornConstants.JobType.MINER: 0,
		ValdornConstants.JobType.GATHERER: 0,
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

	# Attract new settlers when open housing capacity exists.
	var cap: int = building_manager.get_housing_capacity()
	if villagers.size() < cap:
		_arrival_timer += delta
		if _arrival_timer >= ARRIVAL_INTERVAL:
			_arrival_timer = 0.0
			var spawn_cells: Array[Vector2i] = _get_keep_adjacent_cells()
			if not spawn_cells.is_empty():
				spawn_villager(ValdornConstants.JobType.IDLE, spawn_cells[0])
	else:
		_arrival_timer = 0.0

	for v: VillagerData in villagers.values():
		_step_villager(v, delta)
		_update_sprite(v)

	queue_redraw()


func _step_villager(v: VillagerData, delta: float) -> void:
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
		if _assign_storage_delivery(v):
			return

	if _try_assign_job_task(v):
		return

	v.idle_timer += delta
	if v.idle_timer >= WANDER_IDLE_DELAY:
		v.idle_timer = 0.0
		_start_wander(v)


func _try_assign_job_task(v: VillagerData) -> bool:
	match v.job:
		ValdornConstants.JobType.BUILDER:
			var site: BuildingInstance = _find_nearest_unfinished(v.cell)
			if site == null:
				return false
			var occ: Array[Vector2i] = site.get_occupied_cells()
			v.target_building_id = site.id
			if pathfinding.is_adjacent_to_any(v.cell, occ):
				v.state = VillagerData.State.WORKING
				v.work_timer = 0.0
				return true
			var route: Array[Vector2i] = pathfinding.find_path_to_adjacent(v.cell, occ)
			if not route.is_empty():
				v.path = route
				v.state = VillagerData.State.MOVING_TO_WORK
				return true
			v.target_building_id = -1
			return false

		ValdornConstants.JobType.WOODCUTTER:
			return _assign_resource_task(v, ValdornConstants.TerrainType.FOREST)
		ValdornConstants.JobType.MINER:
			return _assign_resource_task(v, ValdornConstants.TerrainType.STONE_DEPOSIT)
		ValdornConstants.JobType.GATHERER:
			return _assign_resource_task(v, ValdornConstants.TerrainType.BERRY_BUSH)
		_:
			return false


func _assign_resource_task(v: VillagerData, terrain: ValdornConstants.TerrainType) -> bool:
	var target: Vector2i = world_map.find_nearest_resource_cell(v.cell, terrain)
	if target == Vector2i(-1, -1):
		return false
	v.target_cell = target
	v.work_timer = 0.0

	var target_list: Array[Vector2i] = [target]
	if pathfinding.is_adjacent_to_any(v.cell, target_list) or v.cell == target:
		v.state = VillagerData.State.WORKING
		return true

	var route: Array[Vector2i] = pathfinding.find_path_to_adjacent(v.cell, target_list)
	if not route.is_empty():
		v.path = route
		v.state = VillagerData.State.MOVING_TO_WORK
		return true

	v.target_cell = Vector2i(-1, -1)
	return false


func _handle_moving_to_work(v: VillagerData, delta: float) -> void:
	if v.job == ValdornConstants.JobType.BUILDER:
		if not building_manager.buildings.has(v.target_building_id) or building_manager.buildings[v.target_building_id].is_constructed:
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

	if v.job == ValdornConstants.JobType.BUILDER:
		if not building_manager.buildings.has(v.target_building_id):
			v.clear_task()
			return
		var site: BuildingInstance = building_manager.buildings[v.target_building_id]
		if site.is_constructed:
			v.clear_task()
			return
		var done: bool = building_manager.advance_construction(site.id, BUILD_WORK_PER_SEC * delta)
		if done:
			v.clear_task()
		return

	# Harvester working loop
	if not world_map.resource_grid.has(v.target_cell):
		v.clear_task()
		return

	var bonus: float = WORKPLACE_BONUS_MULT if _has_matching_workplace(v.job) else 1.0
	v.work_timer += delta * bonus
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
			# Deposit immediately as fallback if no pathable storage exists.
			if game_state != null:
				game_state.add_resource(v.carry_type as ValdornConstants.ResourceType, v.carry_amount)
			v.carry_type = -1
			v.carry_amount = 0
			v.state = VillagerData.State.IDLE


func _assign_storage_delivery(v: VillagerData) -> bool:
	var storage: BuildingInstance = building_manager.get_nearest_building_of_types(
		v.cell,
		[ValdornConstants.BuildingType.KEEP, ValdornConstants.BuildingType.STORAGE],
		true
	)
	if storage == null:
		return false
	var occ: Array[Vector2i] = storage.get_occupied_cells()
	v.target_building_id = storage.id
	if pathfinding.is_adjacent_to_any(v.cell, occ):
		_deposit_carried(v)
		return true
	var route: Array[Vector2i] = pathfinding.find_path_to_adjacent(v.cell, occ)
	if not route.is_empty():
		v.path = route
		v.state = VillagerData.State.MOVING_TO_STORAGE
		return true
	return false


func _handle_moving_to_storage(v: VillagerData, delta: float) -> void:
	if _advance_along_path(v, delta):
		_deposit_carried(v)


func _deposit_carried(v: VillagerData) -> void:
	if game_state != null and v.carry_amount > 0 and v.carry_type >= 0:
		game_state.add_resource(v.carry_type as ValdornConstants.ResourceType, v.carry_amount)
	v.carry_type = -1
	v.carry_amount = 0
	v.clear_task()


func _handle_wandering(v: VillagerData, delta: float) -> void:
	if v.job != ValdornConstants.JobType.IDLE and _try_assign_job_task(v):
		return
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


func _advance_along_path(v: VillagerData, delta: float) -> bool:
	if v.path.is_empty():
		return true
	var speed: float = BASE_WALK_SPEED * pathfinding.get_move_speed_multiplier(v.cell, building_manager)
	var remaining_move: float = speed * delta
	v.anim_time += delta * 7.5 * pathfinding.get_move_speed_multiplier(v.cell, building_manager)

	while remaining_move > 0.0 and not v.path.is_empty():
		var next_cell: Vector2i = v.path[0]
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


func _find_nearest_unfinished(from_cell: Vector2i) -> BuildingInstance:
	var best: BuildingInstance = null
	var best_dist_sq: float = INF
	for b: BuildingInstance in building_manager.get_unfinished_buildings():
		var d_sq: float = Vector2(b.origin - from_cell).length_squared()
		if d_sq < best_dist_sq:
			best_dist_sq = d_sq
			best = b
	return best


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
	var offsets: Array[Vector2i] = [
		Vector2i(0, 1), Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, -1),
	]
	for occ: Vector2i in keep.get_occupied_cells():
		for offset: Vector2i in offsets:
			var n: Vector2i = occ + offset
			if not seen.has(n) and building_manager.is_cell_walkable(n):
				seen[n] = true
				cells.append(n)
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


func _draw() -> void:
	# Tiny crisp carried-resource indicator badge above hauling villagers.
	for v: VillagerData in villagers.values():
		if v.carry_amount <= 0 or v.carry_type < 0:
			continue
		var badge_color := Color(0.62, 0.38, 0.20, 1.0)
		match v.carry_type:
			ValdornConstants.ResourceType.WOOD:
				badge_color = Color(0.68, 0.42, 0.22, 1.0)
			ValdornConstants.ResourceType.STONE:
				badge_color = Color(0.76, 0.78, 0.82, 1.0)
			ValdornConstants.ResourceType.BERRIES:
				badge_color = Color(0.88, 0.24, 0.28, 1.0)
		var p: Vector2 = v.position.round() + Vector2(-2.0, -11.0)
		draw_rect(Rect2(p - Vector2(1.0, 1.0), Vector2(6.0, 5.0)), Color(0.13, 0.11, 0.16, 0.92), true)
		draw_rect(Rect2(p, Vector2(4.0, 3.0)), badge_color, true)
