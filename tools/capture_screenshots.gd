extends SceneTree

## Automated screenshot capture script for Valdorn PR visual verification.
## Saves PNG screenshots of real rendered frames to VALDORN_SCREENSHOT_DIR (default: "screenshots").

const MAIN_SCENE_PATH: String = "res://scenes/main.tscn"
const DEFAULT_DIR: String = "screenshots"


func _initialize() -> void:
	process_frame.connect(_run_capture, CONNECT_ONE_SHOT)


func _run_capture() -> void:
	var out_dir: String = OS.get_environment("VALDORN_SCREENSHOT_DIR")
	if out_dir.is_empty():
		out_dir = DEFAULT_DIR

	var abs_dir: String = ProjectSettings.globalize_path(out_dir) if out_dir.begins_with("res://") or out_dir.begins_with("user://") else out_dir
	var mk_err: Error = DirAccess.make_dir_recursive_absolute(abs_dir)
	if mk_err != OK and mk_err != ERR_ALREADY_EXISTS:
		printerr("ERROR: Failed to create screenshot directory %s (err=%d)" % [abs_dir, mk_err])
		quit(1)
		return

	if DisplayServer.get_name() != "headless":
		DisplayServer.window_set_size(Vector2i(1280, 720))

	# Wait one extra frame and load dynamically so autoloads (GameState) are registered before main.gd compiles.
	await process_frame
	var main_scene: PackedScene = load(MAIN_SCENE_PATH) as PackedScene
	if main_scene == null:
		printerr("ERROR: Failed to load %s" % MAIN_SCENE_PATH)
		quit(1)
		return

	var main: Node2D = main_scene.instantiate() as Node2D
	if main == null:
		printerr("ERROR: Failed to instantiate %s" % MAIN_SCENE_PATH)
		quit(1)
		return
	root.add_child(main)

	# Pause so 01_initial_keep captures clean starting state before villagers wander away.
	var gs: Node = root.get_node_or_null("GameState")
	if gs != null:
		gs.set_time_scale(0.0)

	for _i: int in range(6):
		await process_frame

	if not _save_frame(abs_dir.path_join("01_initial_keep.png")):
		quit(1)
		return

	# Populate a mini-village and step live villager simulation so construction progress bar & walking show clearly.
	var bm: BuildingManager = main.get("building_manager") as BuildingManager
	var vm: VillagerManager = main.get("villager_manager") as VillagerManager
	var cursor: TileCursor = main.get("tile_cursor") as TileCursor
	if bm == null or vm == null or cursor == null:
		printerr("ERROR: Could not resolve BuildingManager, VillagerManager, or TileCursor on Main")
		quit(1)
		return

	var keep: BuildingInstance = _find_keep(bm)
	if keep != null:
		var k: Vector2i = keep.origin
		_try_place(bm, ValdornConstants.BuildingType.COTTAGE, k + Vector2i(-3, 0), true)
		_try_place(bm, ValdornConstants.BuildingType.FARM, k + Vector2i(3, 0), true)
		var site: BuildingInstance = _try_place(bm, ValdornConstants.BuildingType.WOODCUTTER, k + Vector2i(0, 3), false)
		_try_place(bm, ValdornConstants.BuildingType.PATH, k + Vector2i(0, 2), true)
		_try_place(bm, ValdornConstants.BuildingType.PATH, k + Vector2i(1, 2), true)
		_try_place(bm, ValdornConstants.BuildingType.PATH, k + Vector2i(-1, 1), true)
		_try_place(bm, ValdornConstants.BuildingType.PATH, k + Vector2i(2, 1), true)

		# Step simulation a couple of seconds so villagers head to work and the builder starts constructing
		# without clipping the Gatherer behind TopBar.
		if gs != null:
			gs.set_time_scale(1.0)
		for _s: int in range(12):
			vm.tick(0.2)
		if site != null and site.work_done <= 0.0:
			bm.advance_construction(site.id, 14.0)
		if gs != null:
			gs.set_time_scale(0.0)

		# Activate Storage build mode with a valid green ghost preview (freeze mouse polling for screenshot).
		cursor.set_process(false)
		cursor.set_build_mode(int(ValdornConstants.BuildingType.STORAGE))
		var preview_cell: Vector2i = _find_valid_origin(bm, ValdornConstants.BuildingType.STORAGE, k + Vector2i(0, -2))
		if preview_cell != Vector2i(-1, -1):
			cursor.hovered_cell = preview_cell
			cursor.is_hovering = true
			cursor.refresh_preview()
			main.call("_refresh_build_toolbar_state")

	for _i: int in range(5):
		await process_frame

	if not _save_frame(abs_dir.path_join("02_village_and_build_preview.png")):
		quit(1)
		return

	print("Screenshot capture completed successfully.")
	quit(0)


func _save_frame(file_path: String) -> bool:
	var tex: Texture2D = root.get_texture()
	if tex == null:
		printerr("ERROR: Root viewport texture is null")
		return false
	var img: Image = tex.get_image()
	if img == null or img.is_empty():
		printerr("ERROR: Captured image is empty for %s" % file_path)
		return false
	var err: Error = img.save_png(file_path)
	if err != OK:
		printerr("ERROR: Failed to save PNG %s (err=%d)" % [file_path, err])
		return false
	print("Saved screenshot: %s (%dx%d)" % [file_path, img.get_width(), img.get_height()])
	return true


func _find_keep(bm: BuildingManager) -> BuildingInstance:
	for b: BuildingInstance in bm.buildings.values():
		if b.type == ValdornConstants.BuildingType.KEEP:
			return b
	return null


func _find_valid_origin(bm: BuildingManager, b_type: ValdornConstants.BuildingType, preferred: Vector2i) -> Vector2i:
	if bool(bm.can_place(b_type, preferred, false)["ok"]):
		return preferred
	for radius: int in range(1, 8):
		for dy: int in range(-radius, radius + 1):
			for dx: int in range(-radius, radius + 1):
				var candidate: Vector2i = preferred + Vector2i(dx, dy)
				if bool(bm.can_place(b_type, candidate, false)["ok"]):
					return candidate
	return Vector2i(-1, -1)


func _try_place(bm: BuildingManager, b_type: ValdornConstants.BuildingType, origin: Vector2i, completed: bool) -> BuildingInstance:
	var target: Vector2i = _find_valid_origin(bm, b_type, origin)
	if target != Vector2i(-1, -1):
		return bm.place_building(b_type, target, true, completed)
	return null
