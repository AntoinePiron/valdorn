extends ValdornTestSuite

## Unit & integration tests for BuildingCatalog, BuildingManager, and TileCursor demolish safety.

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
	tree.root.add_child(_manager)
	_manager.world_map = _world
	_manager.game_state = _state


func after_each() -> void:
	if _manager != null:
		_manager.clear_all()
		if _manager.get_parent() != null:
			_manager.get_parent().remove_child(_manager)
		_manager.free()
		_manager = null
	if _state != null:
		_state.free()
		_state = null
	if _world != null:
		_world.free()
		_world = null


func _find_open_cell_for(b_type: ValdornConstants.BuildingType) -> Vector2i:
	var center := Vector2i(_world.map_width / 2, _world.map_height / 2)
	for radius: int in range(0, 16):
		for dy: int in range(-radius, radius + 1):
			for dx: int in range(-radius, radius + 1):
				var candidate: Vector2i = center + Vector2i(dx, dy)
				if bool(_manager.can_place(b_type, candidate, false)["ok"]):
					return candidate
	return Vector2i(-1, -1)


func test_initial_keep_placed_near_center_with_housing_and_storage() -> void:
	var keep: BuildingInstance = _manager.place_initial_keep()
	assert_true(keep != null, "Initial Keep should be placed")
	assert_true(keep.is_constructed, "Initial Keep must start completed")
	assert_eq(_manager.get_housing_capacity(), 4)
	assert_eq(_manager.get_storage_capacity(), 200)
	assert_false(_manager.is_cell_walkable(keep.origin), "Keep footprint should block walking")


func test_manager_uses_zero_z_index_for_absolute_layering() -> void:
	assert_eq(_manager.z_index, 0, "BuildingManager must stay at z_index 0 to avoid double-offset")
	var keep: BuildingInstance = _manager.place_initial_keep()
	assert_true(keep != null)
	var sprite: Sprite2D = _manager.get_sprite(keep.id)
	assert_true(sprite != null)
	assert_eq(sprite.z_index, ValdornConstants.Z_BUILDINGS)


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
	var open_cell: Vector2i = _find_open_cell_for(ValdornConstants.BuildingType.COTTAGE)
	var afford_check: Dictionary = _manager.can_place(ValdornConstants.BuildingType.COTTAGE, open_cell, true)
	assert_false(bool(afford_check["ok"]), "Placement must fail when resources are insufficient")


func test_partial_oob_and_partial_overlap_rejected() -> void:
	var max_cell := Vector2i(_world.map_width - 1, _world.map_height - 1)
	var partial_oob: Dictionary = _manager.can_place(ValdornConstants.BuildingType.COTTAGE, max_cell, false)
	assert_false(bool(partial_oob["ok"]), "2x2 Cottage at bottom-right corner must fail")

	var keep: BuildingInstance = _manager.place_initial_keep()
	assert_true(keep != null)
	var partial_overlap: Dictionary = _manager.can_place(
		ValdornConstants.BuildingType.COTTAGE,
		keep.origin + Vector2i(1, 1),
		false
	)
	assert_false(bool(partial_overlap["ok"]), "Partial footprint overlap with Keep must fail")


func test_can_place_fails_without_game_state_for_paid_building() -> void:
	var standalone := BuildingManager.new()
	standalone.world_map = _world
	var origin: Vector2i = _find_open_cell_for(ValdornConstants.BuildingType.COTTAGE)
	var check: Dictionary = standalone.can_place(ValdornConstants.BuildingType.COTTAGE, origin, true)
	assert_false(bool(check["ok"]), "Paid building must not place free when game_state is null")
	assert_true(standalone.place_building(ValdornConstants.BuildingType.COTTAGE, origin) == null)
	standalone.free()


func test_place_building_deducts_resources_and_creates_site() -> void:
	_manager.place_initial_keep()
	var origin: Vector2i = _find_open_cell_for(ValdornConstants.BuildingType.COTTAGE)
	assert_ne(origin, Vector2i(-1, -1))

	var wood_before: int = _state.get_resource(ValdornConstants.ResourceType.WOOD)
	var stone_before: int = _state.get_resource(ValdornConstants.ResourceType.STONE)
	var cottage: BuildingInstance = _manager.place_building(ValdornConstants.BuildingType.COTTAGE, origin)

	assert_true(cottage != null, "Cottage should place successfully")
	assert_false(cottage.is_constructed, "Cottage should start as a construction site")
	assert_eq(_state.get_resource(ValdornConstants.ResourceType.WOOD), wood_before - 10)
	assert_eq(_state.get_resource(ValdornConstants.ResourceType.STONE), stone_before - 4)
	assert_eq(_manager.get_housing_capacity(), 4, "Unfinished cottage must not add housing yet")


func test_path_builds_instantly_stays_walkable_and_has_zero_half_refund() -> void:
	var origin: Vector2i = _find_open_cell_for(ValdornConstants.BuildingType.PATH)
	assert_ne(origin, Vector2i(-1, -1))
	var stone_before: int = _state.get_resource(ValdornConstants.ResourceType.STONE)

	var path_b: BuildingInstance = _manager.place_building(ValdornConstants.BuildingType.PATH, origin)
	assert_true(path_b != null)
	assert_true(path_b.is_constructed, "Stone path should build instantly")
	assert_true(_manager.is_cell_walkable(origin), "Stone path must remain walkable")
	assert_eq(_state.get_resource(ValdornConstants.ResourceType.STONE), stone_before - 1)
	assert_true(BuildingCatalog.compute_instance_refund(path_b).is_empty(), "1-stone path yields 0 refund at 50%")


func test_storage_and_farm_stats_and_walkability() -> void:
	var storage_origin: Vector2i = _find_open_cell_for(ValdornConstants.BuildingType.STORAGE)
	assert_ne(storage_origin, Vector2i(-1, -1))
	var storage: BuildingInstance = _manager.place_building(ValdornConstants.BuildingType.STORAGE, storage_origin)
	assert_true(storage != null)
	assert_eq(_manager.get_storage_capacity(), 0, "Unfinished storage must not add capacity")
	assert_true(_manager.advance_construction(storage.id, 40.0))
	assert_eq(_manager.get_storage_capacity(), 150)
	assert_false(_manager.is_cell_walkable(storage_origin))
	assert_true(_manager.remove_building(storage_origin + Vector2i(1, 0)))
	assert_eq(_manager.get_storage_capacity(), 0, "Demolishing storage must decrement capacity")

	var farm_origin: Vector2i = _find_open_cell_for(ValdornConstants.BuildingType.FARM)
	assert_ne(farm_origin, Vector2i(-1, -1))
	var farm: BuildingInstance = _manager.place_building(ValdornConstants.BuildingType.FARM, farm_origin)
	assert_true(farm != null)
	assert_true(_manager.is_cell_walkable(farm_origin), "Wheat farm must remain walkable")
	assert_eq(_manager.get_sprite(farm.id).z_index, ValdornConstants.Z_FLAT_BUILDINGS)


func test_advance_construction_updates_sprite_and_is_idempotent() -> void:
	_manager.place_initial_keep()
	var origin: Vector2i = _find_open_cell_for(ValdornConstants.BuildingType.COTTAGE)
	var cottage: BuildingInstance = _manager.place_building(ValdornConstants.BuildingType.COTTAGE, origin)
	assert_true(cottage != null)

	var sprite: Sprite2D = _manager.get_sprite(cottage.id)
	var site_region: Rect2 = (sprite.texture as AtlasTexture).region
	assert_eq(site_region, Rect2(BuildingCatalog.get_construction_region(cottage.footprint)))

	var completed_events: Array = []
	_manager.building_completed.connect(func(b: BuildingInstance) -> void: completed_events.append(b.id))

	assert_false(_manager.advance_construction(999999, 10.0), "Unknown ID must return false")
	assert_false(_manager.advance_construction(cottage.id, 0.0), "Zero work must return false")
	assert_false(_manager.advance_construction(cottage.id, -5.0), "Negative work must return false")

	assert_false(_manager.advance_construction(cottage.id, 20.0))
	assert_approx(cottage.get_progress_ratio(), 0.5)
	assert_eq(_manager.get_housing_capacity(), 4)

	assert_true(_manager.advance_construction(cottage.id, 25.0))
	assert_true(cottage.is_constructed)
	assert_eq(_manager.get_housing_capacity(), 8)
	assert_eq(completed_events.size(), 1)

	var built_region: Rect2 = (sprite.texture as AtlasTexture).region
	assert_eq(built_region, Rect2(BuildingCatalog.get_definition(ValdornConstants.BuildingType.COTTAGE)["atlas_region"]))
	assert_false(_manager.advance_construction(cottage.id, 10.0), "Repeat completion must return false")
	assert_eq(completed_events.size(), 1)


func test_remove_untouched_site_refunds_full_cost() -> void:
	var origin: Vector2i = _find_open_cell_for(ValdornConstants.BuildingType.COTTAGE)
	var wood_initial: int = _state.get_resource(ValdornConstants.ResourceType.WOOD)
	var stone_initial: int = _state.get_resource(ValdornConstants.ResourceType.STONE)
	var cottage: BuildingInstance = _manager.place_building(ValdornConstants.BuildingType.COTTAGE, origin)
	assert_true(cottage != null)
	assert_true(_manager.remove_building(origin, 0.5))
	assert_eq(_state.get_resource(ValdornConstants.ResourceType.WOOD), wood_initial, "Untouched site refunds 100% wood")
	assert_eq(_state.get_resource(ValdornConstants.ResourceType.STONE), stone_initial, "Untouched site refunds 100% stone")


func test_remove_via_non_origin_cell_frees_all_cells_and_refunds_half_cost() -> void:
	var origin: Vector2i = _find_open_cell_for(ValdornConstants.BuildingType.COTTAGE)
	var cottage: BuildingInstance = _manager.place_building(ValdornConstants.BuildingType.COTTAGE, origin)
	assert_true(cottage != null)
	_manager.advance_construction(cottage.id, 40.0)
	assert_eq(_manager.get_housing_capacity(), 4)

	var wood_after_build: int = _state.get_resource(ValdornConstants.ResourceType.WOOD)
	var stone_after_build: int = _state.get_resource(ValdornConstants.ResourceType.STONE)

	var removed: bool = _manager.remove_building(origin + Vector2i(1, 1), 0.5)
	assert_true(removed)
	for cell: Vector2i in cottage.get_occupied_cells():
		assert_eq(_manager.get_building_at(cell), null, "All footprint cells must be freed")
	assert_eq(_manager.get_housing_capacity(), 0, "Demolishing completed cottage must decrement housing")
	assert_eq(_state.get_resource(ValdornConstants.ResourceType.WOOD), wood_after_build + 5)
	assert_eq(_state.get_resource(ValdornConstants.ResourceType.STONE), stone_after_build + 2)


func test_demolish_while_tile_cursor_hovers_does_not_crash() -> void:
	var cursor := TileCursor.new()
	cursor.world_map = _world
	cursor.building_manager = _manager
	cursor.set_demolish_mode(true)

	var origin: Vector2i = _find_open_cell_for(ValdornConstants.BuildingType.COTTAGE)
	var cottage: BuildingInstance = _manager.place_building(ValdornConstants.BuildingType.COTTAGE, origin)
	assert_true(cottage != null)

	# Simulate hover directly on the cottage and Main's synchronous callback ordering.
	cursor.hovered_cell = origin
	cursor.is_hovering = true
	cursor.refresh_preview()
	assert_true(cursor.last_placement_valid, "Hovering cottage in demolish mode should be valid")

	var stale_target_seen: Array = []
	_state.resources_changed.connect(func(_r: Dictionary) -> void:
		cursor.refresh_preview()
		if cursor.last_placement_valid and _manager.get_building_at(cursor.hovered_cell) == null:
			stale_target_seen.append(true)
	)
	_manager.building_removed.connect(func(_b: BuildingInstance) -> void:
		cursor.refresh_preview()
		if cursor.last_placement_valid and _manager.get_building_at(cursor.hovered_cell) == null:
			stale_target_seen.append(true)
	)

	assert_true(_manager.remove_building(origin, 0.5))
	assert_false(cursor.last_placement_valid, "After removal, demolish preview must be invalid")
	assert_eq(stale_target_seen.size(), 0, "Callbacks must never see valid=true with null target")
	cursor.free()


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


func test_building_catalog_regions_and_helpers() -> void:
	var atlas_rect := Rect2i(Vector2i.ZERO, BuildingManager.BUILDINGS_ATLAS.get_size())
	var ts: int = ValdornConstants.TILE_SIZE

	for b_type: ValdornConstants.BuildingType in ValdornConstants.BuildingType.values():
		var def: Dictionary = BuildingCatalog.get_definition(b_type)
		assert_false(def.is_empty(), "Missing BuildingCatalog definition for type %d" % int(b_type))
		var fp: Vector2i = def["footprint"]
		var region: Rect2i = def["atlas_region"]
		assert_eq(region.size, fp * ts, "Atlas region size must match footprint for %s" % str(def["name"]))
		assert_true(atlas_rect.encloses(region), "Atlas region out of bounds for %s" % str(def["name"]))

		var site_region: Rect2i = BuildingCatalog.get_construction_region(fp)
		assert_eq(site_region.size, fp * ts, "Construction region size must match footprint %s" % str(fp))
		assert_true(atlas_rect.encloses(site_region), "Construction region out of bounds for %s" % str(fp))

	assert_eq(BuildingCatalog.format_cost({}), "Free")
	var cottage_cost_str: String = BuildingCatalog.format_cost(
		BuildingCatalog.get_definition(ValdornConstants.BuildingType.COTTAGE)["cost"]
	)
	assert_true(cottage_cost_str.contains("Wood") and cottage_cost_str.contains("Stone"))

	for stage_var: Variant in BuildingCatalog.FARM_STAGE_REGIONS.keys():
		var stage_rect: Rect2i = BuildingCatalog.FARM_STAGE_REGIONS[stage_var]
		assert_eq(stage_rect.size, Vector2i(32, 32))
		assert_true(atlas_rect.encloses(stage_rect), "Farm stage region out of bounds for stage %s" % str(stage_var))


func test_farm_crop_lifecycle_and_winter_frost() -> void:
	var origin: Vector2i = _find_open_cell_for(ValdornConstants.BuildingType.FARM)
	assert_ne(origin, Vector2i(-1, -1))
	var farm: BuildingInstance = _manager.place_building(ValdornConstants.BuildingType.FARM, origin, true, true)
	assert_true(farm != null)

	var sprite: Sprite2D = _manager.get_sprite(farm.id)
	assert_eq(farm.crop_stage, BuildingInstance.CropStage.FALLOW)
	assert_eq((sprite.texture as AtlasTexture).region, Rect2(BuildingCatalog.FARM_STAGE_REGIONS[BuildingInstance.CropStage.FALLOW]))

	farm.plant_crop()
	_manager.refresh_building_sprite(farm.id)
	assert_eq(farm.crop_stage, BuildingInstance.CropStage.PLANTED)
	assert_eq((sprite.texture as AtlasTexture).region, Rect2(BuildingCatalog.FARM_STAGE_REGIONS[BuildingInstance.CropStage.PLANTED]))

	for _d: int in range(5):
		_manager.advance_farm_growth(ValdornConstants.Season.SUMMER)
	assert_eq(farm.crop_stage, BuildingInstance.CropStage.GROWING)
	assert_eq((sprite.texture as AtlasTexture).region, Rect2(BuildingCatalog.FARM_STAGE_REGIONS[BuildingInstance.CropStage.GROWING]))

	for _d: int in range(6):
		_manager.advance_farm_growth(ValdornConstants.Season.SUMMER)
	assert_eq(farm.crop_stage, BuildingInstance.CropStage.RIPE)
	assert_eq(farm.crop_yield, 20)
	assert_eq((sprite.texture as AtlasTexture).region, Rect2(BuildingCatalog.FARM_STAGE_REGIONS[BuildingInstance.CropStage.RIPE]))

	assert_eq(farm.harvest_crop(5), 5)
	assert_eq(farm.crop_yield, 15)
	assert_eq(farm.harvest_crop(99), 15)
	assert_eq(farm.crop_stage, BuildingInstance.CropStage.FALLOW)

	farm.plant_crop()
	_manager.apply_winter_frost()
	assert_eq(farm.crop_stage, BuildingInstance.CropStage.FALLOW)
	assert_eq((sprite.texture as AtlasTexture).region, Rect2(BuildingCatalog.FARM_STAGE_REGIONS[BuildingInstance.CropStage.FALLOW]))
