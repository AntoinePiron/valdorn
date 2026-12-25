extends ValdornTestSuite

## Unit tests for GameState resource economy, time scale, and calendar progression.

const GAME_STATE_SCRIPT: GDScript = preload("res://scripts/core/game_state.gd")

var _state: Node


func before_each() -> void:
	_state = GAME_STATE_SCRIPT.new()
	_state.reset_state()


func after_each() -> void:
	if _state != null:
		_state.free()
		_state = null


func test_starting_resources_match_constants() -> void:
	for res_type: Variant in ValdornConstants.STARTING_RESOURCES.keys():
		var expected: int = int(ValdornConstants.STARTING_RESOURCES[res_type])
		assert_eq(_state.get_resource(res_type), expected, "Resource %s mismatch" % str(res_type))


func test_add_resource_increments_and_clamps_zero() -> void:
	var events: Array = []
	_state.resources_changed.connect(func(_r: Dictionary) -> void: events.append(true))

	var initial_wood: int = _state.get_resource(ValdornConstants.ResourceType.WOOD)
	_state.add_resource(ValdornConstants.ResourceType.WOOD, 15)
	assert_eq(_state.get_resource(ValdornConstants.ResourceType.WOOD), initial_wood + 15)

	_state.add_resource(ValdornConstants.ResourceType.WOOD, -9999)
	assert_eq(_state.get_resource(ValdornConstants.ResourceType.WOOD), 0)

	# Zero delta should not emit redundant signal
	var count_before_zero: int = events.size()
	_state.add_resource(ValdornConstants.ResourceType.WOOD, 0)
	assert_eq(events.size(), count_before_zero)


func test_can_afford_and_spend_success() -> void:
	var cost: Dictionary = {
		ValdornConstants.ResourceType.WOOD: 10,
		ValdornConstants.ResourceType.STONE: 5,
	}
	assert_true(_state.can_afford(cost))
	var ok: bool = _state.spend(cost)
	assert_true(ok)
	assert_eq(_state.get_resource(ValdornConstants.ResourceType.WOOD), 30)
	assert_eq(_state.get_resource(ValdornConstants.ResourceType.STONE), 15)


func test_spend_fails_atomically_when_insufficient() -> void:
	var wood_before: int = _state.get_resource(ValdornConstants.ResourceType.WOOD)
	var stone_before: int = _state.get_resource(ValdornConstants.ResourceType.STONE)
	var cost: Dictionary = {
		ValdornConstants.ResourceType.WOOD: 5,
		ValdornConstants.ResourceType.STONE: 9999,
	}
	assert_false(_state.can_afford(cost))
	assert_false(_state.spend(cost))
	assert_eq(_state.get_resource(ValdornConstants.ResourceType.WOOD), wood_before, "Wood must not be deducted")
	assert_eq(_state.get_resource(ValdornConstants.ResourceType.STONE), stone_before, "Stone must not be deducted")


func test_time_scale_and_pause_signals() -> void:
	var captured: Array = []
	_state.speed_changed.connect(func(scale: float, paused: bool) -> void:
		captured.append({ "scale": scale, "paused": paused })
	)

	_state.set_time_scale(2.0)
	assert_false(_state.is_paused)
	assert_approx(_state.time_scale, 2.0)

	_state.set_time_scale(0.0)
	assert_true(_state.is_paused)
	assert_eq(captured.size(), 2)
	assert_true(captured[1]["paused"])


func test_advance_day_rolls_season_and_year() -> void:
	var total_days_in_year: int = ValdornConstants.DAYS_PER_SEASON * ValdornConstants.SEASONS_PER_YEAR
	for _i: int in range(ValdornConstants.DAYS_PER_SEASON):
		_state.advance_day()
	assert_eq(_state.season, ValdornConstants.Season.SUMMER)
	assert_eq(_state.day, 1)
	assert_eq(_state.year, 1)

	var remaining: int = total_days_in_year - ValdornConstants.DAYS_PER_SEASON
	for _i: int in range(remaining):
		_state.advance_day()
	assert_eq(_state.season, ValdornConstants.Season.SPRING)
	assert_eq(_state.day, 1)
	assert_eq(_state.year, 2)
