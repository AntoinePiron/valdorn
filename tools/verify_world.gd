extends SceneTree

## Headless automated verification script for WorldMap (M1).

func _init() -> void:
	var map_a := WorldMap.new()
	map_a.generate_world(ValdornConstants.DEFAULT_MAP_SEED)

	var map_b := WorldMap.new()
	map_b.generate_world(ValdornConstants.DEFAULT_MAP_SEED)

	var failures: PackedStringArray = []

	# 1. Determinism check
	if map_a.terrain_grid.size() != map_a.map_width * map_a.map_height:
		failures.append("Unexpected grid size: %d" % map_a.terrain_grid.size())
	for cell_var: Variant in map_a.terrain_grid.keys():
		var cell: Vector2i = cell_var
		if map_a.terrain_grid[cell] != map_b.terrain_grid[cell]:
			failures.append("Non-deterministic terrain at %s" % str(cell))
			break

	# 2. All terrain types present
	var counts: Dictionary = {}
	for t: ValdornConstants.TerrainType in ValdornConstants.TerrainType.values():
		counts[t] = 0
	for value: Variant in map_a.terrain_grid.values():
		counts[value] = int(counts.get(value, 0)) + 1
	for t: ValdornConstants.TerrainType in ValdornConstants.TerrainType.values():
		var name_str: String = ValdornConstants.TERRAIN_NAMES.get(t, str(t))
		var c: int = int(counts[t])
		print("  %-15s : %d tiles" % [name_str, c])
		if c <= 0:
			failures.append("Missing terrain type: %s" % name_str)

	# 3. Central 5x5 clearing check
	var center := Vector2i(map_a.map_width / 2, map_a.map_height / 2)
	for dy: int in range(-2, 3):
		for dx: int in range(-2, 3):
			var c := center + Vector2i(dx, dy)
			if map_a.get_terrain(c) != ValdornConstants.TerrainType.GRASS:
				failures.append("Center clearing tile %s is not GRASS" % str(c))
			if not map_a.is_buildable(c):
				failures.append("Center clearing tile %s is not buildable" % str(c))

	# 4. Early-game accessibility (stone + berries within 20 tiles of center)
	var has_near_stone: bool = false
	var has_near_berry: bool = false
	for cell_var: Variant in map_a.terrain_grid.keys():
		var cell: Vector2i = cell_var
		if Vector2(cell - center).length() <= 20.0:
			var t: ValdornConstants.TerrainType = map_a.terrain_grid[cell]
			if t == ValdornConstants.TerrainType.STONE_DEPOSIT:
				has_near_stone = true
			elif t == ValdornConstants.TerrainType.BERRY_BUSH:
				has_near_berry = true
	if not has_near_stone:
		failures.append("No STONE_DEPOSIT within 20 tiles of center")
	if not has_near_berry:
		failures.append("No BERRY_BUSH within 20 tiles of center")

	# 5. Bounds check
	if map_a.is_in_bounds(Vector2i(-1, 0)):
		failures.append("Expected (-1, 0) to be out of bounds")
	if map_a.is_in_bounds(Vector2i(map_a.map_width, map_a.map_height)):
		failures.append("Expected (%d, %d) to be out of bounds" % [map_a.map_width, map_a.map_height])

	map_a.free()
	map_b.free()

	if failures.is_empty():
		print("PASS: verify_world.gd — all checks passed (seed=%d)" % ValdornConstants.DEFAULT_MAP_SEED)
		quit(0)
	else:
		for msg: String in failures:
			printerr("FAIL: %s" % msg)
		quit(1)
