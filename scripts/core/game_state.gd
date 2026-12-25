extends Node

## Global simulation state autoload for Valdorn.

signal resources_changed(resources: Dictionary)
signal day_changed(day: int, season: int, year: int)
signal season_changed(season: int, year: int)
signal speed_changed(time_scale: float, is_paused: bool)

var resources: Dictionary = {}
var season: ValdornConstants.Season = ValdornConstants.Season.SPRING
var day: int = 1
var year: int = 1
var day_progress: float = 0.0
var time_scale: float = 1.0
var is_paused: bool = false


func _ready() -> void:
	reset_state()


func _process(delta: float) -> void:
	tick_clock(delta)


func reset_state() -> void:
	resources = ValdornConstants.STARTING_RESOURCES.duplicate()
	season = ValdornConstants.Season.SPRING
	day = 1
	year = 1
	day_progress = 0.0
	time_scale = 1.0
	is_paused = false
	resources_changed.emit(resources.duplicate())
	day_changed.emit(day, season, year)
	season_changed.emit(season, year)
	speed_changed.emit(time_scale, is_paused)


func get_resource(type: ValdornConstants.ResourceType) -> int:
	return int(resources.get(type, 0))


func get_total_resources() -> int:
	var total: int = 0
	for val: Variant in resources.values():
		total += int(val)
	return total


func get_total_food_meals() -> int:
	return get_resource(ValdornConstants.ResourceType.BERRIES) + get_resource(ValdornConstants.ResourceType.BREAD) * 2


func add_resource(type: ValdornConstants.ResourceType, amount: int) -> void:
	if amount == 0:
		return
	var current: int = int(resources.get(type, 0))
	resources[type] = max(0, current + amount)
	resources_changed.emit(resources.duplicate())


func add_resource_capped(type: ValdornConstants.ResourceType, amount: int, storage_cap: int) -> int:
	if amount <= 0 or storage_cap <= 0:
		return 0
	var free_space: int = maxi(0, storage_cap - get_total_resources())
	var accepted: int = mini(amount, free_space)
	if accepted > 0:
		add_resource(type, accepted)
	return accepted


func add_resources(deltas: Dictionary) -> void:
	var changed: bool = false
	for res_type: Variant in deltas.keys():
		var amount: int = int(deltas[res_type])
		if amount == 0:
			continue
		var current: int = int(resources.get(res_type, 0))
		resources[res_type] = max(0, current + amount)
		changed = true
	if changed:
		resources_changed.emit(resources.duplicate())


func can_afford(cost: Dictionary) -> bool:
	for res_type: Variant in cost.keys():
		var required: int = int(cost[res_type])
		if int(resources.get(res_type, 0)) < required:
			return false
	return true


func spend(cost: Dictionary) -> bool:
	if not can_afford(cost):
		return false
	for res_type: Variant in cost.keys():
		var required: int = int(cost[res_type])
		resources[res_type] = max(0, int(resources.get(res_type, 0)) - required)
	resources_changed.emit(resources.duplicate())
	return true


func set_time_scale(scale: float) -> void:
	var clamped: float = max(0.0, scale)
	if clamped == 0.0:
		is_paused = true
	else:
		is_paused = false
		time_scale = clamped
	speed_changed.emit(time_scale, is_paused)


func tick_clock(delta: float) -> int:
	if is_paused or delta <= 0.0 or time_scale <= 0.0:
		return 0
	day_progress += delta * time_scale
	var days_advanced: int = 0
	while day_progress >= ValdornConstants.SECONDS_PER_DAY:
		day_progress -= ValdornConstants.SECONDS_PER_DAY
		advance_day()
		days_advanced += 1
	return days_advanced


func get_day_progress_ratio() -> float:
	return clampf(day_progress / ValdornConstants.SECONDS_PER_DAY, 0.0, 1.0)


func set_season(new_season: ValdornConstants.Season, new_day: int = 1, new_year: int = 1) -> void:
	season = new_season
	day = clampi(new_day, 1, ValdornConstants.DAYS_PER_SEASON)
	year = maxi(1, new_year)
	day_progress = 0.0
	day_changed.emit(day, season, year)
	season_changed.emit(season, year)


func advance_day() -> void:
	day += 1
	var season_rolled: bool = false
	if day > ValdornConstants.DAYS_PER_SEASON:
		day = 1
		var next_season_index: int = (int(season) + 1) % ValdornConstants.SEASONS_PER_YEAR
		season = next_season_index as ValdornConstants.Season
		season_rolled = true
		if season == ValdornConstants.Season.SPRING:
			year += 1
	day_changed.emit(day, season, year)
	if season_rolled:
		season_changed.emit(season, year)
