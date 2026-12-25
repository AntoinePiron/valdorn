extends Node2D

## Main root scene controller for Valdorn (M4).

@onready var world_map: WorldMap = $WorldMap
@onready var building_manager: BuildingManager = $BuildingManager
@onready var villager_manager: VillagerManager = $VillagerManager
@onready var tile_cursor: TileCursor = $TileCursor
@onready var world_camera: WorldCamera = $WorldCamera

@onready var season_effects: SeasonEffects = $HUD/SeasonEffects
@onready var top_panel: PanelContainer = $HUD/TopBar
@onready var alerts_box: HBoxContainer = $HUD/AlertsBox
@onready var jobs_panel: PanelContainer = $HUD/JobsPanel
@onready var bottom_left_panel: PanelContainer = $HUD/BottomLeftBar
@onready var bottom_right_panel: PanelContainer = $HUD/BottomRightBar
@onready var build_bar_panel: PanelContainer = $HUD/BuildBar
@onready var build_buttons_box: HBoxContainer = $HUD/BuildBar/Margin/ButtonsHBox
@onready var speed_group: HBoxContainer = $HUD/TopBar/Margin/HBox/LeftGroup/SpeedGroup
@onready var jobs_header_label: Label = $HUD/JobsPanel/Margin/VBox/HeaderLabel
@onready var jobs_rows_box: VBoxContainer = $HUD/JobsPanel/Margin/VBox/RowsBox

@onready var season_label: Label = $HUD/TopBar/Margin/HBox/LeftGroup/SeasonLabel
@onready var status_label: Label = $HUD/TopBar/Margin/HBox/LeftGroup/StatusLabel
@onready var new_map_button: Button = $HUD/TopBar/Margin/HBox/LeftGroup/NewMapButton
@onready var resources_label: Label = $HUD/TopBar/Margin/HBox/ResourcesLabel
@onready var tile_info_label: Label = $HUD/BottomLeftBar/Margin/HBox/TileInfoLabel
@onready var zoom_label: Label = $HUD/BottomLeftBar/Margin/HBox/ZoomLabel

const INSPECTOR_REFRESH_INTERVAL: float = 0.2

var survival_system: SurvivalSystem = SurvivalSystem.new()

var _build_buttons: Dictionary = {}
var _speed_buttons: Dictionary = {}
var _job_row_widgets: Dictionary = {}
var _demolish_button: Button
var _cancel_button: Button
var _btn_style_normal: StyleBoxFlat
var _btn_style_active: StyleBoxFlat
var _btn_style_hover: StyleBoxFlat
var _btn_style_danger: StyleBoxFlat
var _btn_style_disabled: StyleBoxFlat
var _btn_style_compact: StyleBoxFlat
var _btn_style_compact_hover: StyleBoxFlat
var _btn_style_compact_active: StyleBoxFlat
var _btn_style_compact_disabled: StyleBoxFlat
var _alert_style_warn: StyleBoxFlat
var _alert_style_danger: StyleBoxFlat
var _population: int = 0
var _housing_cap: int = 0
var _storage_cap: int = 0
var _inspector_refresh_timer: float = 0.0
var _suppress_day_survival: bool = false


func _ready() -> void:
	_configure_initial_window()
	_apply_hud_theme()
	_populate_speed_controls()
	_populate_jobs_panel()
	_populate_build_toolbar()

	building_manager.world_map = world_map
	building_manager.game_state = GameState
	villager_manager.initialize(world_map, building_manager, GameState)
	tile_cursor.world_map = world_map
	tile_cursor.building_manager = building_manager

	GameState.resources_changed.connect(_on_resources_changed)
	GameState.day_changed.connect(_on_day_changed)
	GameState.season_changed.connect(_on_season_changed)
	GameState.speed_changed.connect(_on_speed_changed)
	world_map.world_generated.connect(_on_world_generated)
	world_map.terrain_changed.connect(_on_terrain_changed)
	building_manager.village_stats_changed.connect(_on_village_stats_changed)
	building_manager.building_placed.connect(_on_building_changed)
	building_manager.building_completed.connect(_on_building_changed)
	building_manager.building_removed.connect(_on_building_changed)
	villager_manager.population_changed.connect(_on_population_changed)
	villager_manager.jobs_changed.connect(_on_jobs_changed)
	world_camera.zoom_changed.connect(_on_zoom_changed)
	tile_cursor.hovered_cell_changed.connect(_on_hovered_cell_changed)
	tile_cursor.placement_feedback_changed.connect(_on_placement_feedback_changed)
	new_map_button.pressed.connect(_on_new_map_pressed)

	_setup_starting_village()
	_apply_season_visuals(GameState.season)
	_refresh_status()
	_refresh_resources()
	_refresh_speed_buttons()
	_refresh_jobs_panel(villager_manager.get_job_counts())
	_refresh_zoom(world_camera.get_zoom_level())
	_refresh_build_toolbar_state()
	_refresh_alerts()
	_refresh_inspector()


func _setup_starting_village() -> void:
	tile_cursor.clear_mode()
	villager_manager.clear_all()
	building_manager.clear_all()
	var keep: BuildingInstance = building_manager.place_initial_keep()
	villager_manager.spawn_starting_villagers()
	world_camera.configure_bounds(world_map.get_world_pixel_size())
	if keep != null:
		var center_pos := Vector2(
			float(keep.origin.x * ValdornConstants.TILE_SIZE + keep.footprint.x * ValdornConstants.TILE_SIZE / 2),
			float(keep.origin.y * ValdornConstants.TILE_SIZE + keep.footprint.y * ValdornConstants.TILE_SIZE / 2)
		)
		world_camera.center_on(center_pos)
	else:
		world_camera.center_on(world_map.get_world_center())


func _configure_initial_window() -> void:
	if DisplayServer.get_name() == "headless":
		return
	if OS.get_environment("VALDORN_FIXED_WINDOW") == "1":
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
	if event is InputEventMouseButton:
		var mb: InputEventMouseButton = event
		var over_ui: bool = get_viewport().gui_get_hovered_control() != null
		if mb.button_index == MOUSE_BUTTON_LEFT and mb.pressed and not over_ui:
			_handle_left_click()
			return

	if event is InputEventKey:
		var key_ev: InputEventKey = event
		if not key_ev.pressed or key_ev.echo:
			return
		# Ignore OS/editor modifier chords such as Cmd+R / Ctrl+R.
		if key_ev.ctrl_pressed or key_ev.meta_pressed or key_ev.alt_pressed:
			return

		# Top-row 1..9 via physical_keycode (works without Shift on AZERTY) + numpad KP_1..KP_9.
		var build_idx: int = -1
		if key_ev.physical_keycode >= KEY_1 and key_ev.physical_keycode <= KEY_9:
			build_idx = key_ev.physical_keycode - KEY_1
		elif key_ev.keycode >= KEY_KP_1 and key_ev.keycode <= KEY_KP_9:
			build_idx = key_ev.keycode - KEY_KP_1

		if build_idx >= 0:
			var menu_types: Array[ValdornConstants.BuildingType] = BuildingCatalog.get_build_menu_types()
			if build_idx < menu_types.size():
				_toggle_build_type(menu_types[build_idx])
			return

		match key_ev.keycode:
			KEY_SPACE:
				_toggle_pause()
			KEY_R:
				_regenerate_random_map()
			KEY_F:
				_toggle_fullscreen()
			KEY_ESCAPE:
				tile_cursor.clear_mode()
				_refresh_build_toolbar_state()
			KEY_X:
				_toggle_demolish_mode()


func _toggle_pause() -> void:
	if GameState.is_paused:
		GameState.set_time_scale(GameState.time_scale if GameState.time_scale > 0.0 else 1.0)
	else:
		GameState.set_time_scale(0.0)


func _handle_left_click() -> void:
	if not tile_cursor.is_hovering:
		return
	if tile_cursor.is_in_build_mode():
		var b_type: ValdornConstants.BuildingType = tile_cursor.selected_building_type as ValdornConstants.BuildingType
		var placed: BuildingInstance = building_manager.place_building(b_type, tile_cursor.hovered_cell)
		if placed != null:
			tile_cursor.refresh_preview()
			_refresh_build_toolbar_state()
	elif tile_cursor.demolish_mode:
		if building_manager.remove_building(tile_cursor.hovered_cell):
			tile_cursor.refresh_preview()
			_refresh_build_toolbar_state()


func _toggle_build_type(b_type: ValdornConstants.BuildingType) -> void:
	if tile_cursor.selected_building_type == int(b_type):
		tile_cursor.clear_mode()
	else:
		tile_cursor.set_build_mode(int(b_type))
	_refresh_build_toolbar_state()


func _toggle_demolish_mode() -> void:
	tile_cursor.set_demolish_mode(not tile_cursor.demolish_mode)
	_refresh_build_toolbar_state()


func _toggle_fullscreen() -> void:
	if DisplayServer.get_name() == "headless":
		return
	var mode: DisplayServer.WindowMode = DisplayServer.window_get_mode()
	if mode == DisplayServer.WINDOW_MODE_FULLSCREEN:
		DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED)
	else:
		DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_FULLSCREEN)


func _process(delta: float) -> void:
	if not tile_cursor.is_hovering or tile_cursor.is_in_build_mode() or tile_cursor.demolish_mode:
		_inspector_refresh_timer = 0.0
		return
	_inspector_refresh_timer += delta
	if _inspector_refresh_timer >= INSPECTOR_REFRESH_INTERVAL:
		_inspector_refresh_timer = 0.0
		_refresh_inspector()


func _apply_hud_theme() -> void:
	var panel_style := StyleBoxFlat.new()
	panel_style.bg_color = Color(0.13, 0.11, 0.13, 0.90)
	panel_style.border_color = Color(0.68, 0.54, 0.30, 0.92)
	panel_style.set_border_width_all(1)
	panel_style.set_corner_radius_all(4)

	top_panel.add_theme_stylebox_override("panel", panel_style)
	jobs_panel.add_theme_stylebox_override("panel", panel_style)
	bottom_left_panel.add_theme_stylebox_override("panel", panel_style)
	bottom_right_panel.add_theme_stylebox_override("panel", panel_style)
	build_bar_panel.add_theme_stylebox_override("panel", panel_style)

	_btn_style_normal = StyleBoxFlat.new()
	_btn_style_normal.bg_color = Color(0.24, 0.19, 0.15, 0.95)
	_btn_style_normal.border_color = Color(0.64, 0.52, 0.32, 0.85)
	_btn_style_normal.set_border_width_all(1)
	_btn_style_normal.set_corner_radius_all(3)
	_btn_style_normal.content_margin_left = 8
	_btn_style_normal.content_margin_right = 8
	_btn_style_normal.content_margin_top = 4
	_btn_style_normal.content_margin_bottom = 4

	_btn_style_hover = _btn_style_normal.duplicate() as StyleBoxFlat
	_btn_style_hover.bg_color = Color(0.35, 0.27, 0.19, 0.98)
	_btn_style_hover.border_color = Color(0.92, 0.76, 0.38, 0.95)

	# Compensate margins when border grows from 1px to 2px so button size never jitters.
	_btn_style_active = _btn_style_normal.duplicate() as StyleBoxFlat
	_btn_style_active.bg_color = Color(0.46, 0.35, 0.18, 0.98)
	_btn_style_active.border_color = Color(0.98, 0.84, 0.42, 1.0)
	_btn_style_active.set_border_width_all(2)
	_btn_style_active.content_margin_left = 7
	_btn_style_active.content_margin_right = 7
	_btn_style_active.content_margin_top = 3
	_btn_style_active.content_margin_bottom = 3

	_btn_style_danger = _btn_style_normal.duplicate() as StyleBoxFlat
	_btn_style_danger.bg_color = Color(0.46, 0.18, 0.18, 0.98)
	_btn_style_danger.border_color = Color(0.96, 0.40, 0.36, 1.0)
	_btn_style_danger.set_border_width_all(2)
	_btn_style_danger.content_margin_left = 7
	_btn_style_danger.content_margin_right = 7
	_btn_style_danger.content_margin_top = 3
	_btn_style_danger.content_margin_bottom = 3

	_btn_style_disabled = _btn_style_normal.duplicate() as StyleBoxFlat
	_btn_style_disabled.bg_color = Color(0.17, 0.14, 0.13, 0.88)
	_btn_style_disabled.border_color = Color(0.44, 0.37, 0.27, 0.72)

	_btn_style_compact = _btn_style_normal.duplicate() as StyleBoxFlat
	_btn_style_compact.content_margin_left = 6
	_btn_style_compact.content_margin_right = 6
	_btn_style_compact.content_margin_top = 2
	_btn_style_compact.content_margin_bottom = 2

	_btn_style_compact_hover = _btn_style_hover.duplicate() as StyleBoxFlat
	_btn_style_compact_hover.content_margin_left = 6
	_btn_style_compact_hover.content_margin_right = 6
	_btn_style_compact_hover.content_margin_top = 2
	_btn_style_compact_hover.content_margin_bottom = 2

	_btn_style_compact_active = _btn_style_active.duplicate() as StyleBoxFlat
	_btn_style_compact_active.content_margin_left = 5
	_btn_style_compact_active.content_margin_right = 5
	_btn_style_compact_active.content_margin_top = 1
	_btn_style_compact_active.content_margin_bottom = 1

	_btn_style_compact_disabled = _btn_style_disabled.duplicate() as StyleBoxFlat
	_btn_style_compact_disabled.content_margin_left = 6
	_btn_style_compact_disabled.content_margin_right = 6
	_btn_style_compact_disabled.content_margin_top = 2
	_btn_style_compact_disabled.content_margin_bottom = 2

	_alert_style_warn = StyleBoxFlat.new()
	_alert_style_warn.bg_color = Color(0.24, 0.17, 0.09, 0.92)
	_alert_style_warn.border_color = Color(0.92, 0.68, 0.24, 0.96)
	_alert_style_warn.set_border_width_all(1)
	_alert_style_warn.set_corner_radius_all(3)
	_alert_style_warn.content_margin_left = 8
	_alert_style_warn.content_margin_right = 8
	_alert_style_warn.content_margin_top = 3
	_alert_style_warn.content_margin_bottom = 3

	_alert_style_danger = _alert_style_warn.duplicate() as StyleBoxFlat
	_alert_style_danger.bg_color = Color(0.28, 0.10, 0.10, 0.94)
	_alert_style_danger.border_color = Color(0.94, 0.36, 0.34, 0.98)

	new_map_button.add_theme_stylebox_override("normal", _btn_style_compact)
	new_map_button.add_theme_stylebox_override("hover", _btn_style_compact_hover)
	new_map_button.add_theme_stylebox_override("pressed", _btn_style_compact_active)
	new_map_button.add_theme_stylebox_override("disabled", _btn_style_compact_disabled)


func _populate_speed_controls() -> void:
	var speeds: Array[Dictionary] = [
		{ "label": "||", "scale": 0.0 },
		{ "label": "1×", "scale": 1.0 },
		{ "label": "2×", "scale": 2.0 },
		{ "label": "4×", "scale": 4.0 },
	]
	for item: Dictionary in speeds:
		var scale_val: float = float(item["scale"])
		var btn := Button.new()
		btn.focus_mode = Control.FOCUS_NONE
		btn.text = str(item["label"])
		btn.custom_minimum_size = Vector2(26.0, 20.0)
		btn.add_theme_font_size_override("font_size", 11)
		btn.add_theme_color_override("font_color", Color(0.96, 0.92, 0.82, 1.0))
		btn.pressed.connect(func() -> void: GameState.set_time_scale(scale_val))
		speed_group.add_child(btn)
		_speed_buttons[scale_val] = btn


func _refresh_speed_buttons() -> void:
	for scale_var: Variant in _speed_buttons.keys():
		var scale_val: float = float(scale_var)
		var btn: Button = _speed_buttons[scale_var]
		var active: bool = (GameState.is_paused and scale_val == 0.0) or (not GameState.is_paused and is_equal_approx(GameState.time_scale, scale_val))
		var style: StyleBoxFlat = _btn_style_compact_active if active else _btn_style_compact
		btn.add_theme_stylebox_override("normal", style)
		btn.add_theme_stylebox_override("hover", style if active else _btn_style_compact_hover)
		btn.add_theme_stylebox_override("pressed", _btn_style_compact_active)
		btn.add_theme_stylebox_override("disabled", _btn_style_compact_disabled)


func _populate_jobs_panel() -> void:
	for job: ValdornConstants.JobType in VillagerManager.ASSIGNABLE_JOBS:
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 6)

		var name_label := Label.new()
		name_label.text = str(ValdornConstants.JOB_NAMES.get(job, "?"))
		name_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		name_label.add_theme_font_size_override("font_size", 12)
		name_label.add_theme_color_override("font_color", Color(0.95, 0.92, 0.84, 1.0))
		row.add_child(name_label)

		var minus_btn := Button.new()
		minus_btn.focus_mode = Control.FOCUS_NONE
		minus_btn.text = "-"
		minus_btn.custom_minimum_size = Vector2(22.0, 20.0)
		minus_btn.add_theme_font_size_override("font_size", 12)
		minus_btn.add_theme_stylebox_override("normal", _btn_style_compact)
		minus_btn.add_theme_stylebox_override("hover", _btn_style_compact_hover)
		minus_btn.add_theme_stylebox_override("pressed", _btn_style_compact_active)
		minus_btn.add_theme_stylebox_override("disabled", _btn_style_compact_disabled)
		minus_btn.add_theme_color_override("font_color", Color(0.96, 0.92, 0.82, 1.0))
		minus_btn.add_theme_color_override("font_disabled_color", Color(0.64, 0.60, 0.54, 0.92))
		minus_btn.pressed.connect(func() -> void: villager_manager.adjust_job_count(job, -1))
		row.add_child(minus_btn)

		var count_label := Label.new()
		count_label.text = "0"
		count_label.custom_minimum_size = Vector2(18.0, 0.0)
		count_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		count_label.add_theme_font_size_override("font_size", 12)
		count_label.add_theme_color_override("font_color", Color(0.98, 0.88, 0.52, 1.0))
		row.add_child(count_label)

		var plus_btn := Button.new()
		plus_btn.focus_mode = Control.FOCUS_NONE
		plus_btn.text = "+"
		plus_btn.custom_minimum_size = Vector2(22.0, 20.0)
		plus_btn.add_theme_font_size_override("font_size", 12)
		plus_btn.add_theme_stylebox_override("normal", _btn_style_compact)
		plus_btn.add_theme_stylebox_override("hover", _btn_style_compact_hover)
		plus_btn.add_theme_stylebox_override("pressed", _btn_style_compact_active)
		plus_btn.add_theme_stylebox_override("disabled", _btn_style_compact_disabled)
		plus_btn.add_theme_color_override("font_color", Color(0.96, 0.92, 0.82, 1.0))
		plus_btn.add_theme_color_override("font_disabled_color", Color(0.64, 0.60, 0.54, 0.92))
		plus_btn.pressed.connect(func() -> void: villager_manager.adjust_job_count(job, 1))
		row.add_child(plus_btn)

		jobs_rows_box.add_child(row)
		_job_row_widgets[job] = {
			"minus": minus_btn,
			"count": count_label,
			"plus": plus_btn,
		}


func _refresh_jobs_panel(counts: Dictionary) -> void:
	var idle_count: int = int(counts.get(ValdornConstants.JobType.IDLE, 0))
	jobs_header_label.text = "Jobs (Idle: %d)" % idle_count
	for job_var: Variant in _job_row_widgets.keys():
		var job: ValdornConstants.JobType = job_var
		var widgets: Dictionary = _job_row_widgets[job]
		var c: int = int(counts.get(job, 0))
		(widgets["count"] as Label).text = str(c)
		(widgets["minus"] as Button).disabled = c <= 0
		(widgets["plus"] as Button).disabled = idle_count <= 0


func _populate_build_toolbar() -> void:
	for b_type: ValdornConstants.BuildingType in BuildingCatalog.get_build_menu_types():
		var def: Dictionary = BuildingCatalog.get_definition(b_type)
		var fp: Vector2i = def["footprint"]
		var instant_tag: String = " · Instant" if float(def["work_required"]) <= 0.0 else ""
		var btn_label: String = str(def.get("button_label", def["name"]))
		var btn := Button.new()
		btn.focus_mode = Control.FOCUS_NONE
		btn.text = "[%s] %s" % [str(def["hotkey"]), btn_label]
		btn.tooltip_text = "%s (%d×%d%s)\n%s\nCost: %s" % [
			str(def["name"]),
			fp.x,
			fp.y,
			instant_tag,
			str(def["description"]),
			BuildingCatalog.format_cost(def["cost"]),
		]
		btn.add_theme_font_size_override("font_size", 12)
		btn.add_theme_color_override("font_color", Color(0.96, 0.92, 0.82, 1.0))
		btn.pressed.connect(_toggle_build_type.bind(b_type))
		build_buttons_box.add_child(btn)
		_build_buttons[b_type] = btn

	var sep := VSeparator.new()
	build_buttons_box.add_child(sep)

	_demolish_button = Button.new()
	_demolish_button.focus_mode = Control.FOCUS_NONE
	_demolish_button.text = "[X] Demolish"
	_demolish_button.tooltip_text = "Remove a building (50% refund; 100% for untouched sites)"
	_demolish_button.add_theme_font_size_override("font_size", 12)
	_demolish_button.add_theme_color_override("font_color", Color(0.98, 0.72, 0.68, 1.0))
	_demolish_button.pressed.connect(_toggle_demolish_mode)
	build_buttons_box.add_child(_demolish_button)

	_cancel_button = Button.new()
	_cancel_button.focus_mode = Control.FOCUS_NONE
	_cancel_button.text = "[Esc]"
	_cancel_button.tooltip_text = "Return to inspect mode"
	_cancel_button.add_theme_font_size_override("font_size", 12)
	_cancel_button.add_theme_color_override("font_color", Color(0.90, 0.86, 0.78, 1.0))
	_cancel_button.add_theme_color_override("font_disabled_color", Color(0.64, 0.60, 0.54, 0.92))
	_cancel_button.pressed.connect(func() -> void:
		tile_cursor.clear_mode()
		_refresh_build_toolbar_state()
	)
	build_buttons_box.add_child(_cancel_button)


func _refresh_build_toolbar_state() -> void:
	for b_type_var: Variant in _build_buttons.keys():
		var b_type: ValdornConstants.BuildingType = b_type_var
		var btn: Button = _build_buttons[b_type]
		var def: Dictionary = BuildingCatalog.get_definition(b_type)
		var affordable: bool = GameState.can_afford(def["cost"])
		var active: bool = tile_cursor.selected_building_type == int(b_type)
		var style: StyleBoxFlat = _btn_style_active if active else _btn_style_normal
		btn.add_theme_stylebox_override("normal", style)
		btn.add_theme_stylebox_override("hover", style if active else _btn_style_hover)
		btn.add_theme_stylebox_override("pressed", style)
		btn.modulate = Color(1.0, 1.0, 1.0, 1.0) if (affordable or active) else Color(0.68, 0.64, 0.62, 0.88)

	if _demolish_button != null:
		var d_style: StyleBoxFlat = _btn_style_danger if tile_cursor.demolish_mode else _btn_style_normal
		_demolish_button.add_theme_stylebox_override("normal", d_style)
		_demolish_button.add_theme_stylebox_override("hover", d_style if tile_cursor.demolish_mode else _btn_style_hover)
		_demolish_button.add_theme_stylebox_override("pressed", d_style)

	if _cancel_button != null:
		var in_tool_mode: bool = tile_cursor.is_in_build_mode() or tile_cursor.demolish_mode
		_cancel_button.add_theme_stylebox_override("normal", _btn_style_normal)
		_cancel_button.add_theme_stylebox_override("hover", _btn_style_hover)
		_cancel_button.add_theme_stylebox_override("pressed", _btn_style_active)
		_cancel_button.add_theme_stylebox_override("disabled", _btn_style_disabled)
		# Keep visible to prevent horizontal layout jitter in the centered HBoxContainer.
		_cancel_button.disabled = not in_tool_mode


func _on_new_map_pressed() -> void:
	_regenerate_random_map()


func _regenerate_random_map() -> void:
	_suppress_day_survival = true
	GameState.reset_state()
	var new_seed: int = int(randi() % 99999) + 1
	world_map.generate_world(new_seed)
	_setup_starting_village()
	_apply_season_visuals(GameState.season)
	_suppress_day_survival = false
	_refresh_status()
	_refresh_resources()
	_refresh_speed_buttons()
	_refresh_jobs_panel(villager_manager.get_job_counts())
	_refresh_build_toolbar_state()
	_refresh_alerts()
	_refresh_inspector()


func _apply_season_visuals(season: ValdornConstants.Season) -> void:
	world_map.apply_season(season)
	building_manager.apply_season_tint(season)
	if season_effects != null:
		season_effects.set_season(season)


func _on_world_generated(_seed_value: int) -> void:
	_refresh_status()


func _on_terrain_changed(_cell: Vector2i, _new_terrain: ValdornConstants.TerrainType) -> void:
	_refresh_inspector()


func _on_village_stats_changed(housing_cap: int, storage_cap: int) -> void:
	_housing_cap = housing_cap
	_storage_cap = storage_cap
	_refresh_status()
	_refresh_alerts()


func _on_population_changed(pop: int, housing_cap: int) -> void:
	_population = pop
	_housing_cap = housing_cap
	_refresh_status()
	_refresh_alerts()


func _on_jobs_changed(counts: Dictionary) -> void:
	_refresh_jobs_panel(counts)


func _on_building_changed(_building: BuildingInstance) -> void:
	tile_cursor.refresh_preview()
	_refresh_inspector()


func _on_resources_changed(_resources: Dictionary) -> void:
	_refresh_resources()
	_refresh_status()
	_refresh_build_toolbar_state()
	_refresh_alerts()
	tile_cursor.refresh_preview()


func _on_day_changed(_day: int, _season: int, _year: int) -> void:
	if not _suppress_day_survival:
		survival_system.process_day(GameState, building_manager, villager_manager)
	_refresh_status()
	_refresh_alerts()
	_refresh_inspector()


func _on_season_changed(season: int, _year: int) -> void:
	_apply_season_visuals(season as ValdornConstants.Season)
	_refresh_status()
	_refresh_alerts()


func _on_speed_changed(_time_scale: float, _is_paused: bool) -> void:
	_refresh_speed_buttons()
	_refresh_status()


func _on_zoom_changed(zoom_level: float) -> void:
	_refresh_zoom(zoom_level)


func _on_hovered_cell_changed(_cell: Vector2i, _in_bounds: bool) -> void:
	_refresh_inspector()


func _on_placement_feedback_changed(_cell: Vector2i, _in_bounds: bool, _valid: bool, _reason: String) -> void:
	_refresh_inspector()


func _refresh_status() -> void:
	var season_name: String = ValdornConstants.SEASON_NAMES.get(GameState.season, "?")
	var season_color: Color = ValdornConstants.SEASON_COLORS.get(GameState.season, Color(0.98, 0.94, 0.84, 1.0))
	season_label.text = "Y%d · %s" % [GameState.year, season_name]
	season_label.add_theme_color_override("font_color", season_color)
	status_label.text = "D%d  |  Seed: %d  |  Pop: %d/%d  |  Cap: %d/%d" % [
		GameState.day,
		world_map.map_seed,
		_population,
		_housing_cap,
		GameState.get_total_resources(),
		_storage_cap,
	]


func _refresh_alerts() -> void:
	if alerts_box == null or not is_inside_tree():
		return
	for child: Node in alerts_box.get_children():
		alerts_box.remove_child(child)
		child.free()
	if building_manager == null or villager_manager == null:
		alerts_box.visible = false
		return

	var alerts: Array[Dictionary] = survival_system.evaluate_alerts(GameState, building_manager, villager_manager)
	alerts_box.visible = not alerts.is_empty()
	for alert: Dictionary in alerts:
		var is_danger: bool = str(alert.get("severity", "warn")) == "danger"
		var pill := PanelContainer.new()
		pill.mouse_filter = Control.MOUSE_FILTER_IGNORE
		pill.add_theme_stylebox_override("panel", _alert_style_danger if is_danger else _alert_style_warn)
		var lbl := Label.new()
		lbl.text = str(alert.get("text", ""))
		lbl.add_theme_font_size_override("font_size", 11)
		lbl.add_theme_color_override(
			"font_color",
			Color(0.98, 0.72, 0.68, 1.0) if is_danger else Color(0.98, 0.86, 0.56, 1.0)
		)
		pill.add_child(lbl)
		alerts_box.add_child(pill)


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


func _refresh_inspector() -> void:
	if tile_cursor.is_in_build_mode():
		var b_type: ValdornConstants.BuildingType = tile_cursor.selected_building_type as ValdornConstants.BuildingType
		var def: Dictionary = BuildingCatalog.get_definition(b_type)
		if def.is_empty():
			return
		var fp: Vector2i = def["footprint"]
		var cost_text: String = BuildingCatalog.format_cost(def["cost"])
		if not tile_cursor.is_hovering:
			tile_info_label.text = "Build %s (%d×%d) · %s" % [str(def["name"]), fp.x, fp.y, cost_text]
		elif tile_cursor.last_placement_valid:
			tile_info_label.text = "Place %s · %s · OK" % [str(def["name"]), cost_text]
		else:
			tile_info_label.text = "%s · %s" % [str(def["name"]), tile_cursor.last_placement_reason]
		return

	if tile_cursor.demolish_mode:
		if not tile_cursor.is_hovering:
			tile_info_label.text = "Demolish: click a building"
		else:
			var target: BuildingInstance = building_manager.get_building_at(tile_cursor.hovered_cell)
			if target != null and tile_cursor.last_placement_valid:
				var name_str: String = str(BuildingCatalog.get_definition(target.type)["name"])
				var refunds: Dictionary = BuildingCatalog.compute_instance_refund(target)
				if refunds.is_empty():
					tile_info_label.text = "Demolish %s (No refund)" % name_str
				elif not target.is_constructed and target.work_done <= 0.0:
					tile_info_label.text = "Cancel %s (Full refund: +%s)" % [name_str, BuildingCatalog.format_cost(refunds)]
				else:
					tile_info_label.text = "Demolish %s (+%s)" % [name_str, BuildingCatalog.format_cost(refunds)]
			else:
				tile_info_label.text = "Demolish: %s" % tile_cursor.last_placement_reason
		return

	if not tile_cursor.is_hovering:
		tile_info_label.text = "Hover a tile to inspect"
		return

	var cell: Vector2i = tile_cursor.hovered_cell
	var here: Array[VillagerData] = villager_manager.get_villagers_at_cell(cell)
	if not here.is_empty():
		var v: VillagerData = here[0]
		var job_name: String = str(ValdornConstants.JOB_NAMES.get(v.job, "?"))
		var extra: String = " (+%d)" % (here.size() - 1) if here.size() > 1 else ""
		tile_info_label.text = "%s (%s)%s · %s · Food %d%% · Warm %d%%" % [
			v.villager_name,
			job_name,
			extra,
			v.get_action_label(),
			int(round(v.hunger)),
			int(round(v.warmth)),
		]
		return

	var existing: BuildingInstance = building_manager.get_building_at(cell)
	if existing != null:
		var b_name: String = str(BuildingCatalog.get_definition(existing.type)["name"])
		if existing.is_constructed:
			if existing.type == ValdornConstants.BuildingType.FARM:
				tile_info_label.text = "(%d, %d) · %s (%s)" % [cell.x, cell.y, b_name, existing.get_crop_status_label()]
			else:
				tile_info_label.text = "(%d, %d) · %s (Built)" % [cell.x, cell.y, b_name]
		else:
			var pct: int = int(round(existing.get_progress_ratio() * 100.0))
			tile_info_label.text = "(%d, %d) · %s (Site %d%%)" % [cell.x, cell.y, b_name, pct]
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
