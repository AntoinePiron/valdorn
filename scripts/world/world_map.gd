class_name WorldMap
extends Node2D

## Procedural 2D tile-based medieval world map built on dual TileMapLayers.

signal world_generated(seed_value: int)
signal terrain_changed(cell: Vector2i, new_terrain: ValdornConstants.TerrainType)

const TILESET_TEXTURE: Texture2D = preload("res://assets/tilesets/terrain_tileset.png")
const TILESET_SUMMER: Texture2D = preload("res://assets/tilesets/terrain_summer.png")
const TILESET_AUTUMN: Texture2D = preload("res://assets/tilesets/terrain_autumn.png")
const TILESET_WINTER: Texture2D = preload("res://assets/tilesets/terrain_winter.png")

# Atlas coordinates in terrain_tileset.png (4x3 grid of 16x16 tiles)
const ATLAS_GRASS_BASE := Vector2i(0, 0)
const ATLAS_GRASS_TUFTS := Vector2i(1, 0)
const ATLAS_GRASS_FLOWERS := Vector2i(2, 0)
const ATLAS_GRASS_CLOVER := Vector2i(3, 0)
const ATLAS_WATER_A := Vector2i(0, 1)
const ATLAS_WATER_B := Vector2i(1, 1)
const ATLAS_SHORE := Vector2i(2, 1)
const ATLAS_FERTILE_GRASS := Vector2i(3, 1)
const ATLAS_PINE := Vector2i(0, 2)
const ATLAS_OAK := Vector2i(1, 2)
const ATLAS_STONE := Vector2i(2, 2)
const ATLAS_BERRY := Vector2i(3, 2)

@export var map_width: int = ValdornConstants.DEFAULT_MAP_WIDTH
@export var map_height: int = ValdornConstants.DEFAULT_MAP_HEIGHT
@export var map_seed: int = ValdornConstants.DEFAULT_MAP_SEED

var ground_layer: TileMapLayer
var feature_layer: TileMapLayer
var terrain_grid: Dictionary = {}
var resource_grid: Dictionary = {}
var current_season: ValdornConstants.Season = ValdornConstants.Season.SPRING

var _tileset: TileSet
var _atlas_source: TileSetAtlasSource


func _ready() -> void:
	_ensure_layers()
	generate_world(map_seed)


func _ensure_layers() -> void:
	if ground_layer == null:
		ground_layer = get_node_or_null("GroundLayer") as TileMapLayer
		if ground_layer == null:
			ground_layer = TileMapLayer.new()
			ground_layer.name = "GroundLayer"
			add_child(ground_layer)
	if feature_layer == null:
		feature_layer = get_node_or_null("FeatureLayer") as TileMapLayer
		if feature_layer == null:
			feature_layer = TileMapLayer.new()
			feature_layer.name = "FeatureLayer"
			add_child(feature_layer)

	ground_layer.z_index = 0
	feature_layer.z_index = 1

	if _tileset == null:
		_tileset = _build_tileset()
	ground_layer.tile_set = _tileset
	feature_layer.tile_set = _tileset


func _build_tileset() -> TileSet:
	var ts := TileSet.new()
	ts.tile_size = Vector2i(ValdornConstants.TILE_SIZE, ValdornConstants.TILE_SIZE)

	var source := TileSetAtlasSource.new()
	source.texture = _get_season_texture(current_season)
	source.texture_region_size = Vector2i(ValdornConstants.TILE_SIZE, ValdornConstants.TILE_SIZE)

	for row: int in range(3):
		for col: int in range(4):
			source.create_tile(Vector2i(col, row))

	_atlas_source = source
	ts.add_source(source, 0)
	return ts


func _get_season_texture(season: ValdornConstants.Season) -> Texture2D:
	match season:
		ValdornConstants.Season.SUMMER:
			return TILESET_SUMMER
		ValdornConstants.Season.AUTUMN:
			return TILESET_AUTUMN
		ValdornConstants.Season.WINTER:
			return TILESET_WINTER
		_:
			return TILESET_TEXTURE


func apply_season(season: ValdornConstants.Season) -> void:
	current_season = season
	if _atlas_source != null:
		_atlas_source.texture = _get_season_texture(season)


func generate_world(seed_value: int) -> void:
	_ensure_layers()
	map_seed = seed_value
	terrain_grid.clear()
	resource_grid.clear()
	ground_layer.clear()
	feature_layer.clear()

	var rng := RandomNumberGenerator.new()
	rng.seed = map_seed

	var elevation_noise := FastNoiseLite.new()
	elevation_noise.seed = map_seed
	elevation_noise.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	elevation_noise.frequency = 0.065
	elevation_noise.fractal_octaves = 3

	var moisture_noise := FastNoiseLite.new()
	moisture_noise.seed = map_seed + 137
	moisture_noise.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	moisture_noise.frequency = 0.095
	moisture_noise.fractal_octaves = 2

	var stone_noise := FastNoiseLite.new()
	stone_noise.seed = map_seed + 421
	stone_noise.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	stone_noise.frequency = 0.14
	stone_noise.fractal_octaves = 2

	var center := Vector2i(map_width / 2, map_height / 2)
	var clearing_radius: float = 7.0

	# Pass 1: Elevation -> water vs land
	for y: int in range(map_height):
		for x: int in range(map_width):
			var cell := Vector2i(x, y)
			var dist_center: float = Vector2(cell - center).length()
			var elev: float = elevation_noise.get_noise_2d(float(x), float(y))

			# Slight edge bias to encourage lakes/rivers near outer border
			var edge_dist_x: float = minf(float(x), float(map_width - 1 - x)) / float(map_width)
			var edge_dist_y: float = minf(float(y), float(map_height - 1 - y)) / float(map_height)
			var edge_factor: float = minf(edge_dist_x, edge_dist_y)
			var adjusted_elev: float = elev - maxf(0.0, 0.10 - edge_factor) * 1.4

			if dist_center > clearing_radius and adjusted_elev < -0.24:
				terrain_grid[cell] = ValdornConstants.TerrainType.WATER
			else:
				terrain_grid[cell] = ValdornConstants.TerrainType.GRASS

	# Pass 2: Convert land orthogonally adjacent to water into SHORE
	var shore_cells: Array[Vector2i] = []
	var cardinals: Array[Vector2i] = [
		Vector2i(1, 0),
		Vector2i(-1, 0),
		Vector2i(0, 1),
		Vector2i(0, -1),
	]
	for y: int in range(map_height):
		for x: int in range(map_width):
			var cell := Vector2i(x, y)
			if terrain_grid[cell] != ValdornConstants.TerrainType.GRASS:
				continue
			for offset: Vector2i in cardinals:
				var neighbor: Vector2i = cell + offset
				if is_in_bounds(neighbor) and terrain_grid[neighbor] == ValdornConstants.TerrainType.WATER:
					shore_cells.append(cell)
					break
	for cell: Vector2i in shore_cells:
		terrain_grid[cell] = ValdornConstants.TerrainType.SHORE

	# Guarantee at least a small pond if the seed produced no water at all
	if not _has_terrain_type(ValdornConstants.TerrainType.WATER):
		_carve_fallback_pond(center, rng)

	# Pass 3: Forests, stone outcrops, and berry groves outside the central clearing
	for y: int in range(map_height):
		for x: int in range(map_width):
			var cell := Vector2i(x, y)
			if terrain_grid[cell] != ValdornConstants.TerrainType.GRASS:
				continue
			var dist_center: float = Vector2(cell - center).length()
			if dist_center <= clearing_radius:
				continue

			var moist: float = moisture_noise.get_noise_2d(float(x), float(y))
			var stone_v: float = stone_noise.get_noise_2d(float(x), float(y))
			var roll: float = rng.randf()

			if stone_v > 0.44 and dist_center > clearing_radius + 1.5 and roll < 0.72:
				_set_resource_terrain(cell, ValdornConstants.TerrainType.STONE_DEPOSIT)
			elif moist > 0.14 and roll < 0.78:
				_set_resource_terrain(cell, ValdornConstants.TerrainType.FOREST)
			elif moist > 0.02 and moist <= 0.14 and roll < 0.08:
				_set_resource_terrain(cell, ValdornConstants.TerrainType.BERRY_BUSH)

	# Pass 4: Guarantee accessible early-game resources within 10..18 tiles of center
	_ensure_near_cluster(center, ValdornConstants.TerrainType.STONE_DEPOSIT, 10.0, 18.0, 3, rng)
	_ensure_near_cluster(center, ValdornConstants.TerrainType.BERRY_BUSH, 9.0, 16.0, 3, rng)

	# Pass 5: Paint both TileMapLayers
	for y: int in range(map_height):
		for x: int in range(map_width):
			var cell := Vector2i(x, y)
			var terrain: ValdornConstants.TerrainType = terrain_grid[cell]
			var dist_center: float = Vector2(cell - center).length()

			if terrain == ValdornConstants.TerrainType.WATER:
				var water_tile: Vector2i = ATLAS_WATER_A if rng.randf() < 0.55 else ATLAS_WATER_B
				ground_layer.set_cell(cell, 0, water_tile)
			elif terrain == ValdornConstants.TerrainType.SHORE:
				ground_layer.set_cell(cell, 0, ATLAS_SHORE)
			else:
				ground_layer.set_cell(cell, 0, _pick_grass_tile(dist_center, rng))

			match terrain:
				ValdornConstants.TerrainType.FOREST:
					var tree_tile: Vector2i = ATLAS_PINE if rng.randf() < 0.5 else ATLAS_OAK
					feature_layer.set_cell(cell, 0, tree_tile)
				ValdornConstants.TerrainType.STONE_DEPOSIT:
					feature_layer.set_cell(cell, 0, ATLAS_STONE)
				ValdornConstants.TerrainType.BERRY_BUSH:
					feature_layer.set_cell(cell, 0, ATLAS_BERRY)
				_:
					pass

	world_generated.emit(map_seed)


func _set_resource_terrain(cell: Vector2i, terrain: ValdornConstants.TerrainType) -> void:
	terrain_grid[cell] = terrain
	if ValdornConstants.TERRAIN_RESOURCES.has(terrain):
		resource_grid[cell] = (ValdornConstants.TERRAIN_RESOURCES[terrain] as Dictionary).duplicate()


func _pick_grass_tile(dist_center: float, rng: RandomNumberGenerator) -> Vector2i:
	if dist_center < 5.5 and rng.randf() < 0.72:
		return ATLAS_FERTILE_GRASS
	var r: float = rng.randf()
	if r < 0.58:
		return ATLAS_GRASS_BASE
	elif r < 0.78:
		return ATLAS_GRASS_TUFTS
	elif r < 0.90:
		return ATLAS_GRASS_FLOWERS
	return ATLAS_GRASS_CLOVER


func _has_terrain_type(target: ValdornConstants.TerrainType) -> bool:
	for value: Variant in terrain_grid.values():
		if value == target:
			return true
	return false


func _carve_fallback_pond(center: Vector2i, rng: RandomNumberGenerator) -> void:
	var offset_x: int = 16 if rng.randf() < 0.5 else -16
	var offset_y: int = rng.randi_range(-10, 10)
	var pond_center := Vector2i(
		clampi(center.x + offset_x, 6, map_width - 7),
		clampi(center.y + offset_y, 6, map_height - 7)
	)
	for dy: int in range(-3, 4):
		for dx: int in range(-3, 4):
			var c := pond_center + Vector2i(dx, dy)
			if not is_in_bounds(c):
				continue
			var d: float = Vector2(dx, dy).length()
			if d <= 2.3:
				terrain_grid[c] = ValdornConstants.TerrainType.WATER
			elif d <= 3.4 and terrain_grid[c] == ValdornConstants.TerrainType.GRASS:
				terrain_grid[c] = ValdornConstants.TerrainType.SHORE


func _ensure_near_cluster(
	center: Vector2i,
	terrain: ValdornConstants.TerrainType,
	min_radius: float,
	max_radius: float,
	cluster_size: int,
	rng: RandomNumberGenerator
) -> void:
	for cell_var: Variant in terrain_grid.keys():
		var cell: Vector2i = cell_var
		if terrain_grid[cell] == terrain and Vector2(cell - center).length() <= max_radius + 2.0:
			return

	var candidates: Array[Vector2i] = []
	for y: int in range(map_height):
		for x: int in range(map_width):
			var c := Vector2i(x, y)
			if terrain_grid[c] != ValdornConstants.TerrainType.GRASS:
				continue
			var d: float = Vector2(c - center).length()
			if d >= min_radius and d <= max_radius:
				candidates.append(c)

	if candidates.is_empty():
		return

	var anchor: Vector2i = candidates[rng.randi_range(0, candidates.size() - 1)]
	_set_resource_terrain(anchor, terrain)
	var placed: int = 1
	var offsets: Array[Vector2i] = [
		Vector2i(1, 0),
		Vector2i(-1, 0),
		Vector2i(0, 1),
		Vector2i(0, -1),
		Vector2i(1, 1),
		Vector2i(-1, 1),
	]
	for offset: Vector2i in offsets:
		if placed >= cluster_size:
			break
		var neighbor: Vector2i = anchor + offset
		if is_in_bounds(neighbor) and terrain_grid[neighbor] == ValdornConstants.TerrainType.GRASS:
			_set_resource_terrain(neighbor, terrain)
			placed += 1


func is_in_bounds(cell: Vector2i) -> bool:
	return cell.x >= 0 and cell.x < map_width and cell.y >= 0 and cell.y < map_height


func world_to_cell(world_pos: Vector2) -> Vector2i:
	return Vector2i(
		int(floor(world_pos.x / float(ValdornConstants.TILE_SIZE))),
		int(floor(world_pos.y / float(ValdornConstants.TILE_SIZE)))
	)


func cell_to_world_center(cell: Vector2i) -> Vector2:
	var half: float = float(ValdornConstants.TILE_SIZE) * 0.5
	return Vector2(
		float(cell.x * ValdornConstants.TILE_SIZE) + half,
		float(cell.y * ValdornConstants.TILE_SIZE) + half
	)


func get_terrain(cell: Vector2i) -> ValdornConstants.TerrainType:
	return terrain_grid.get(cell, ValdornConstants.TerrainType.GRASS) as ValdornConstants.TerrainType


func get_resource_info(cell: Vector2i) -> Dictionary:
	if not resource_grid.has(cell):
		return {}
	return (resource_grid[cell] as Dictionary).duplicate()


func harvest_resource(cell: Vector2i, amount: int) -> Dictionary:
	if amount <= 0 or not resource_grid.has(cell):
		return {}
	var info: Dictionary = resource_grid[cell]
	var remaining: int = int(info.get("amount", 0))
	if remaining <= 0:
		return {}
	var taken: int = mini(amount, remaining)
	var new_remaining: int = remaining - taken
	var res_type: ValdornConstants.ResourceType = info["type"]
	var depleted: bool = new_remaining <= 0

	if depleted:
		resource_grid.erase(cell)
		terrain_grid[cell] = ValdornConstants.TerrainType.GRASS
		if feature_layer != null:
			feature_layer.erase_cell(cell)
		terrain_changed.emit(cell, ValdornConstants.TerrainType.GRASS)
	else:
		info["amount"] = new_remaining
		resource_grid[cell] = info

	return {
		"type": res_type,
		"amount": taken,
		"depleted": depleted,
	}


func find_nearest_resource_cells(
	from_cell: Vector2i,
	terrain_type: ValdornConstants.TerrainType,
	max_candidates: int = 8,
	max_radius: int = -1
) -> Array[Vector2i]:
	var matches: Array[Vector2i] = []
	for cell_var: Variant in resource_grid.keys():
		var cell: Vector2i = cell_var
		if terrain_grid.get(cell, ValdornConstants.TerrainType.GRASS) != terrain_type:
			continue
		if max_radius >= 0:
			if abs(cell.x - from_cell.x) > max_radius or abs(cell.y - from_cell.y) > max_radius:
				continue
		matches.append(cell)

	matches.sort_custom(func(a: Vector2i, b: Vector2i) -> bool:
		return Vector2(a - from_cell).length_squared() < Vector2(b - from_cell).length_squared()
	)

	if max_candidates > 0 and matches.size() > max_candidates:
		matches.resize(max_candidates)
	return matches


func find_nearest_resource_cell(
	from_cell: Vector2i,
	terrain_type: ValdornConstants.TerrainType,
	max_radius: int = 36
) -> Vector2i:
	var cells: Array[Vector2i] = find_nearest_resource_cells(from_cell, terrain_type, 1, max_radius)
	if cells.is_empty():
		return Vector2i(-1, -1)
	return cells[0]


func is_walkable(cell: Vector2i) -> bool:
	if not is_in_bounds(cell):
		return false
	var t: ValdornConstants.TerrainType = get_terrain(cell)
	return t != ValdornConstants.TerrainType.WATER and t != ValdornConstants.TerrainType.STONE_DEPOSIT


func is_buildable(cell: Vector2i) -> bool:
	if not is_in_bounds(cell):
		return false
	var t: ValdornConstants.TerrainType = get_terrain(cell)
	return t == ValdornConstants.TerrainType.GRASS or t == ValdornConstants.TerrainType.SHORE


func get_world_pixel_size() -> Vector2:
	return Vector2(
		float(map_width * ValdornConstants.TILE_SIZE),
		float(map_height * ValdornConstants.TILE_SIZE)
	)


func get_world_center() -> Vector2:
	return get_world_pixel_size() * 0.5
