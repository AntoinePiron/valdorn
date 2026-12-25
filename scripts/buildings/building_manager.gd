class_name BuildingManager
extends Node2D

## Manages building placement, construction progress, demolition refunds, and sprite rendering.

signal building_placed(building: BuildingInstance)
signal building_completed(building: BuildingInstance)
signal building_removed(building: BuildingInstance)
signal village_stats_changed(housing_cap: int, storage_cap: int)

const BUILDINGS_ATLAS: Texture2D = preload("res://assets/sprites/buildings_atlas.png")

var world_map: WorldMap
var game_state: Node
var buildings: Dictionary[int, BuildingInstance] = {}
var cell_to_building: Dictionary[Vector2i, BuildingInstance] = {}

var _sprites: Dictionary[int, Sprite2D] = {}
var _next_id: int = 1


func _ready() -> void:
	# Keep manager at z_index 0 so child sprites use absolute world layer z-indices directly.
	z_index = 0


func _get_state() -> Node:
	if game_state != null:
		return game_state
	if is_inside_tree():
		return get_node_or_null("/root/GameState")
	return null


func can_place(
	type: ValdornConstants.BuildingType,
	origin: Vector2i,
	check_cost: bool = true
) -> Dictionary:
	var def: Dictionary = BuildingCatalog.get_definition(type)
	if def.is_empty():
		return { "ok": false, "reason": "Unknown building" }
	if world_map == null:
		return { "ok": false, "reason": "World map unavailable" }

	var footprint: Vector2i = def["footprint"]
	for dy: int in range(footprint.y):
		for dx: int in range(footprint.x):
			var cell: Vector2i = origin + Vector2i(dx, dy)
			if not world_map.is_in_bounds(cell):
				return { "ok": false, "reason": "Out of bounds" }
			if cell_to_building.has(cell):
				return { "ok": false, "reason": "Space occupied" }
			if not world_map.is_buildable(cell):
				var terrain_name: String = ValdornConstants.TERRAIN_NAMES.get(
					world_map.get_terrain(cell),
					"terrain"
				)
				return { "ok": false, "reason": "Blocked by %s" % terrain_name }

	if check_cost:
		var cost: Dictionary = def["cost"]
		if not cost.is_empty():
			var state: Node = _get_state()
			if state == null:
				return { "ok": false, "reason": "Game state unavailable" }
			if not state.can_afford(cost):
				return { "ok": false, "reason": "Not enough resources" }

	return { "ok": true, "reason": "" }


func place_building(
	type: ValdornConstants.BuildingType,
	origin: Vector2i,
	free_placement: bool = false,
	start_completed: bool = false
) -> BuildingInstance:
	var check: Dictionary = can_place(type, origin, not free_placement)
	if not bool(check["ok"]):
		return null

	var def: Dictionary = BuildingCatalog.get_definition(type)
	var cost: Dictionary = def["cost"]
	var state: Node = _get_state()
	if not free_placement and not cost.is_empty() and state == null:
		return null

	var instance := BuildingInstance.new(
		_next_id,
		type,
		origin,
		def["footprint"],
		float(def["work_required"]),
		start_completed
	)
	_next_id += 1

	# Register occupancy & sprite before spending so synchronous resources_changed listeners see final state.
	buildings[instance.id] = instance
	for cell: Vector2i in instance.get_occupied_cells():
		cell_to_building[cell] = instance

	var sprite := Sprite2D.new()
	sprite.centered = false
	sprite.position = Vector2(
		float(origin.x * ValdornConstants.TILE_SIZE),
		float(origin.y * ValdornConstants.TILE_SIZE)
	)
	sprite.z_index = int(def["z_index"])
	sprite.texture = _make_building_texture(instance)
	add_child(sprite)
	_sprites[instance.id] = sprite

	if not free_placement and not cost.is_empty() and state != null:
		if not state.spend(cost):
			# Roll back if spend unexpectedly failed.
			for cell: Vector2i in instance.get_occupied_cells():
				cell_to_building.erase(cell)
			buildings.erase(instance.id)
			if sprite.get_parent() != null:
				sprite.get_parent().remove_child(sprite)
			sprite.free()
			_sprites.erase(instance.id)
			return null

	building_placed.emit(instance)
	village_stats_changed.emit(get_housing_capacity(), get_storage_capacity())
	return instance


func place_initial_keep() -> BuildingInstance:
	if world_map == null:
		return null
	var base := Vector2i(world_map.map_width / 2 - 1, world_map.map_height / 2 - 1)
	var max_radius: int = maxi(world_map.map_width, world_map.map_height)
	for radius: int in range(0, max_radius):
		for dy: int in range(-radius, radius + 1):
			for dx: int in range(-radius, radius + 1):
				if abs(dx) != radius and abs(dy) != radius:
					continue
				var candidate: Vector2i = base + Vector2i(dx, dy)
				if bool(can_place(ValdornConstants.BuildingType.KEEP, candidate, false)["ok"]):
					return place_building(ValdornConstants.BuildingType.KEEP, candidate, true, true)
	return null


func advance_construction(building_id: int, work_amount: float) -> bool:
	if not buildings.has(building_id):
		return false
	var instance: BuildingInstance = buildings[building_id]
	var completed_now: bool = instance.add_work(work_amount)
	if completed_now:
		if _sprites.has(building_id):
			var sprite: Sprite2D = _sprites[building_id]
			sprite.texture = _make_building_texture(instance)
		building_completed.emit(instance)
		village_stats_changed.emit(get_housing_capacity(), get_storage_capacity())
	return completed_now


func remove_building(cell: Vector2i, refund_ratio: float = 0.5) -> bool:
	var instance: BuildingInstance = get_building_at(cell)
	if instance == null:
		return false
	if instance.type == ValdornConstants.BuildingType.KEEP:
		return false

	var refunds: Dictionary = BuildingCatalog.compute_instance_refund(instance, refund_ratio)

	# Remove occupancy and sprite first so synchronous signal listeners never observe stale state.
	for occupied_cell: Vector2i in instance.get_occupied_cells():
		cell_to_building.erase(occupied_cell)
	buildings.erase(instance.id)

	if _sprites.has(instance.id):
		var sprite: Sprite2D = _sprites[instance.id]
		if sprite.get_parent() != null:
			sprite.get_parent().remove_child(sprite)
		sprite.free()
		_sprites.erase(instance.id)

	var state: Node = _get_state()
	if state != null and not refunds.is_empty():
		state.add_resources(refunds)

	building_removed.emit(instance)
	village_stats_changed.emit(get_housing_capacity(), get_storage_capacity())
	return true


func clear_all() -> void:
	for sprite: Sprite2D in _sprites.values():
		if sprite != null:
			if sprite.get_parent() != null:
				sprite.get_parent().remove_child(sprite)
			sprite.free()
	_sprites.clear()
	buildings.clear()
	cell_to_building.clear()
	_next_id = 1
	village_stats_changed.emit(0, 0)


func get_building_at(cell: Vector2i) -> BuildingInstance:
	return cell_to_building.get(cell, null)


func get_sprite(building_id: int) -> Sprite2D:
	return _sprites.get(building_id, null)


func get_housing_capacity() -> int:
	var total: int = 0
	for b: BuildingInstance in buildings.values():
		if b.is_constructed:
			total += int(BuildingCatalog.get_definition(b.type).get("housing", 0))
	return total


func get_storage_capacity() -> int:
	var total: int = 0
	for b: BuildingInstance in buildings.values():
		if b.is_constructed:
			total += int(BuildingCatalog.get_definition(b.type).get("storage", 0))
	return total


func is_cell_walkable(cell: Vector2i) -> bool:
	if world_map == null or not world_map.is_walkable(cell):
		return false
	var b: BuildingInstance = get_building_at(cell)
	if b != null:
		return bool(BuildingCatalog.get_definition(b.type).get("walkable", false))
	return true


func _make_building_texture(instance: BuildingInstance) -> AtlasTexture:
	var tex := AtlasTexture.new()
	tex.atlas = BUILDINGS_ATLAS
	if instance.is_constructed:
		tex.region = Rect2(BuildingCatalog.get_definition(instance.type)["atlas_region"])
	else:
		tex.region = Rect2(BuildingCatalog.get_construction_region(instance.footprint))
	return tex
