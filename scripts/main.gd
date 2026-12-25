extends Node2D

## Main bootstrap scene for Valdorn (M0).

@onready var status_label: Label = $HUD/Panel/Margin/VBox/StatusLabel
@onready var resources_label: Label = $HUD/Panel/Margin/VBox/ResourcesLabel


func _ready() -> void:
	GameState.resources_changed.connect(_on_resources_changed)
	GameState.day_changed.connect(_on_day_changed)
	GameState.speed_changed.connect(_on_speed_changed)
	_refresh_hud()


func _on_resources_changed(_resources: Dictionary) -> void:
	_refresh_hud()


func _on_day_changed(_day: int, _season: int, _year: int) -> void:
	_refresh_hud()


func _on_speed_changed(_time_scale: float, _is_paused: bool) -> void:
	_refresh_hud()


func _refresh_hud() -> void:
	var season_name: String = ValdornConstants.SEASON_NAMES.get(GameState.season, "?")
	var speed_text: String = "PAUSED" if GameState.is_paused else "×%.0f" % GameState.time_scale
	status_label.text = "Year %d  ·  %s  ·  Day %d  ·  [%s]" % [
		GameState.year,
		season_name,
		GameState.day,
		speed_text,
	]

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
		parts.append("%s: %d" % [label, GameState.get_resource(res_type)])
	resources_label.text = "   |   ".join(parts)
