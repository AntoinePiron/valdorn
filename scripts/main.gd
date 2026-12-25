extends Node2D

## Main root scene controller for Valdorn (M1).

@onready var world_map: WorldMap = $WorldMap
@onready var tile_cursor: TileCursor = $TileCursor
@onready var world_camera: WorldCamera = $WorldCamera

@onready var top_panel: PanelContainer = $HUD/TopBar
@onready var bottom_left_panel: PanelContainer = $HUD/BottomLeftBar
@onready var bottom_right_panel: PanelContainer = $HUD/BottomRightBar

@onready var status_label: Label = $HUD/TopBar/Margin/HBox/LeftGroup/StatusLabel
@onready var new_map_button: Button = $HUD/TopBar/Margin/HBox/LeftGroup/NewMapButton
@onready var resources_label: Label = $HUD/TopBar/Margin/HBox/ResourcesLabel
@onready var tile_info_label: Label = $HUD/BottomLeftBar/Margin/HBox/TileInfoLabel
@onready var zoom_label: Label = $HUD/BottomLeftBar/Margin/HBox/ZoomLabel


func _ready() -> void:
	_configure_initial_window()
	_apply_hud_theme()

	tile_cursor.world_map = world_map
	world_camera.configure_bounds(world_map.get_world_pixel_size())
	world_camera.center_on(world_map.get_world_center())

	GameState.resources_changed.connect(_on_resources_changed)
	GameState.day_changed.connect(_on_day_changed)
	GameState.speed_changed.connect(_on_speed_changed)
	world_map.world_generated.connect(_on_world_generated)
	world_camera.zoom_changed.connect(_on_zoom_changed)
	tile_cursor.hovered_cell_changed.connect(_on_hovered_cell_changed)
	new_map_button.pressed.connect(_on_new_map_pressed)

	_refresh_status()
	_refresh_resources()
	_refresh_zoom(world_camera.get_zoom_level())
	_refresh_tile_info(Vector2i(-1, -1), false)


func _configure_initial_window() -> void:
	if DisplayServer.get_name() == "headless":
		return
	var screen_index: int = DisplayServer.window_get_current_screen()
	var usable: Rect2i = DisplayServer.screen_get_usable_rect(screen_index)
	if usable.size.x <= 0 or usable.size.y <= 0:
		return
	var target_size := Vector2i(int(float(usable.size.x) * 0.88), int(float(usable.size.y) * 0.88))
	var target_pos: Vector2i = usable.position + (usable.size - target_size) / 2
	DisplayServer.window_set_size(target_size)
	DisplayServer.window_set_position(target_pos)


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey:
		var key_ev: InputEventKey = event
		if key_ev.pressed and not key_ev.echo:
			if key_ev.keycode == KEY_R:
				_regenerate_random_map()
			elif key_ev.keycode == KEY_F:
				_toggle_fullscreen()


func _toggle_fullscreen() -> void:
	if DisplayServer.get_name() == "headless":
		return
	var mode: DisplayServer.WindowMode = DisplayServer.window_get_mode()
	if mode == DisplayServer.WINDOW_MODE_FULLSCREEN:
		DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED)
	else:
		DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_FULLSCREEN)


func _apply_hud_theme() -> void:
	var panel_style := StyleBoxFlat.new()
	panel_style.bg_color = Color(0.13, 0.11, 0.13, 0.88)
	panel_style.border_color = Color(0.68, 0.54, 0.30, 0.92)
	panel_style.set_border_width_all(1)
	panel_style.set_corner_radius_all(4)

	top_panel.add_theme_stylebox_override("panel", panel_style)
	bottom_left_panel.add_theme_stylebox_override("panel", panel_style)
	bottom_right_panel.add_theme_stylebox_override("panel", panel_style)

	var btn_normal := StyleBoxFlat.new()
	btn_normal.bg_color = Color(0.28, 0.21, 0.15, 0.96)
	btn_normal.border_color = Color(0.92, 0.76, 0.38, 0.92)
	btn_normal.set_border_width_all(1)
	btn_normal.set_corner_radius_all(3)
	btn_normal.content_margin_left = 10
	btn_normal.content_margin_right = 10
	btn_normal.content_margin_top = 4
	btn_normal.content_margin_bottom = 4

	var btn_hover := btn_normal.duplicate() as StyleBoxFlat
	btn_hover.bg_color = Color(0.38, 0.29, 0.20, 0.98)

	new_map_button.add_theme_stylebox_override("normal", btn_normal)
	new_map_button.add_theme_stylebox_override("hover", btn_hover)
	new_map_button.add_theme_stylebox_override("pressed", btn_hover)


func _on_new_map_pressed() -> void:
	_regenerate_random_map()


func _regenerate_random_map() -> void:
	var new_seed: int = int(randi() % 99999) + 1
	world_map.generate_world(new_seed)
	world_camera.configure_bounds(world_map.get_world_pixel_size())
	world_camera.center_on(world_map.get_world_center())


func _on_world_generated(_seed_value: int) -> void:
	_refresh_status()
	_refresh_tile_info(tile_cursor.hovered_cell, tile_cursor.is_hovering)


func _on_resources_changed(_resources: Dictionary) -> void:
	_refresh_resources()


func _on_day_changed(_day: int, _season: int, _year: int) -> void:
	_refresh_status()


func _on_speed_changed(_time_scale: float, _is_paused: bool) -> void:
	_refresh_status()


func _on_zoom_changed(zoom_level: float) -> void:
	_refresh_zoom(zoom_level)


func _on_hovered_cell_changed(cell: Vector2i, in_bounds: bool) -> void:
	_refresh_tile_info(cell, in_bounds)


func _refresh_status() -> void:
	var season_name: String = ValdornConstants.SEASON_NAMES.get(GameState.season, "?")
	status_label.text = "Y%d · %s D%d  |  Seed: %d" % [
		GameState.year,
		season_name,
		GameState.day,
		world_map.map_seed,
	]


func _refresh_resources() -> void:
	var parts: PackedStringArray = []
	for res_type: ValdornConstants.ResourceType in [
		ValdornConstants.ResourceType.WOOD,
		ValdornConstants.ResourceType.STONE,
		ValdornConstants.ResourceType.FIREWOOD,
		ValdornConstants.ResourceType.BERRIES,
		ValdornConstants.ResourceType.WHEAT,
		ValdornConstants.ResourceType.BREAD,
	]:
		var label: String = ValdornConstants.RESOURCE_SHORT_LABELS.get(res_type, "?")
		parts.append("%s %d" % [label, GameState.get_resource(res_type)])
	resources_label.text = "  ".join(parts)


func _refresh_zoom(zoom_level: float) -> void:
	zoom_label.text = "%.1f×" % zoom_level


func _refresh_tile_info(cell: Vector2i, in_bounds: bool) -> void:
	if not in_bounds:
		tile_info_label.text = "Hover a tile to inspect"
		return

	var terrain: ValdornConstants.TerrainType = world_map.get_terrain(cell)
	var terrain_name: String = ValdornConstants.TERRAIN_NAMES.get(terrain, "?")
	var res_info: Dictionary = world_map.get_resource_info(cell)

	if not res_info.is_empty():
		var res_type: ValdornConstants.ResourceType = res_info["type"]
		var res_name: String = ValdornConstants.RESOURCE_SHORT_LABELS.get(res_type, "?")
		var amount: int = int(res_info["amount"])
		tile_info_label.text = "(%d, %d) · %s · %d %s" % [cell.x, cell.y, terrain_name, amount, res_name]
	elif world_map.is_buildable(cell):
		tile_info_label.text = "(%d, %d) · %s · Buildable" % [cell.x, cell.y, terrain_name]
	else:
		tile_info_label.text = "(%d, %d) · %s · Impassable" % [cell.x, cell.y, terrain_name]
