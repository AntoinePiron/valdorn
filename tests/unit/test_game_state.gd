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
	assert_eq(events.size(), 2, "Expected 2 emissions before zero delta")

	# Zero delta should not emit redundant signal
	var count_before_zero: int = events.size()
	_state.add_resource(ValdornConstants.ResourceType.WOOD, 0)
	assert_eq(events.size(), count_before_zero)


func test_add_resources_batches_single_signal_emission() -> void:
	var events: Array = []
	_state.resources_changed.connect(func(_r: Dictionary) -> void: events.append(true))

	var wood_before: int = _state.get_resource(ValdornConstants.ResourceType.WOOD)
	var stone_before: int = _state.get_resource(ValdornConstants.ResourceType.STONE)
	_state.add_resources({
		ValdornConstants.ResourceType.WOOD: 5,
		ValdornConstants.ResourceType.STONE: 2,
	})
	assert_eq(_state.get_resource(ValdornConstants.ResourceType.WOOD), wood_before + 5)
	assert_eq(_state.get_resource(ValdornConstants.ResourceType.STONE), stone_before + 2)
	assert_eq(events.size(), 1, "Batched add_resources must emit only once")

	_state.add_resources({ ValdornConstants.ResourceType.WOOD: 0 })
	assert_eq(events.size(), 1, "Zero-only batch must not emit")


func test_can_afford_and_spend_success() -> void:
	var events: Array = []
	_state.resources_changed.connect(func(_r: Dictionary) -> void: events.append(true))

	var wood_before: int = _state.get_resource(ValdornConstants.ResourceType.WOOD)
	var stone_before: int = _state.get_resource(ValdornConstants.ResourceType.STONE)
	var cost: Dictionary = {
		ValdornConstants.ResourceType.WOOD: 10,
		ValdornConstants.ResourceType.STONE: 5,
	}
	assert_true(_state.can_afford(cost))
	var ok: bool = _state.spend(cost)
	assert_true(ok)
	assert_eq(_state.get_resource(ValdornConstants.ResourceType.WOOD), wood_before - 10)
	assert_eq(_state.get_resource(ValdornConstants.ResourceType.STONE), stone_before - 5)
	assert_eq(events.size(), 1, "Successful spend should emit resources_changed once")


func test_spend_fails_atomically_when_insufficient() -> void:
	var events: Array = []
	_state.resources_changed.connect(func(_r: Dictionary) -> void: events.append(true))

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
	assert_eq(events.size(), 0, "Failed spend must not emit resources_changed")


func test_time_scale_pause_resume_and_signals() -> void:
	var captured: Array = []
	_state.speed_changed.connect(func(scale: float, paused: bool) -> void:
		captured.append({ "scale": scale, "paused": paused })
	)

	_state.set_time_scale(2.0)
	assert_false(_state.is_paused)
	assert_approx(_state.time_scale, 2.0)

	_state.set_time_scale(0.0)
	assert_true(_state.is_paused)
	assert_approx(_state.time_scale, 2.0, 0.001, "Pausing should preserve last non-zero time_scale")

	# Negative scale clamps to paused
	_state.set_time_scale(4.0)
	_state.set_time_scale(-1.0)
	assert_true(_state.is_paused)
	assert_approx(_state.time_scale, 4.0)

	assert_eq(captured.size(), 4)
	if captured.size() >= 4:
		assert_false(bool(captured[0]["paused"]))
		assert_true(bool(captured[1]["paused"]))
		assert_false(bool(captured[2]["paused"]))
		assert_approx(float(captured[2]["scale"]), 4.0)
		assert_true(bool(captured[3]["paused"]))


func test_advance_day_rolls_season_and_year() -> void:
	var day_events: Array = []
	_state.day_changed.connect(func(d: int, s: int, y: int) -> void:
		day_events.append({ "day": d, "season": s, "year": y })
	)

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

	assert_eq(day_events.size(), total_days_in_year)
	if day_events.size() >= total_days_in_year:
		var season_roll: Dictionary = day_events[ValdornConstants.DAYS_PER_SEASON - 1]
		assert_eq(int(season_roll["day"]), 1)
		assert_eq(int(season_roll["season"]), int(ValdornConstants.Season.SUMMER))
		assert_eq(int(season_roll["year"]), 1)
		var year_roll: Dictionary = day_events[total_days_in_year - 1]
		assert_eq(int(year_roll["day"]), 1)
		assert_eq(int(year_roll["season"]), int(ValdornConstants.Season.SPRING))
		assert_eq(int(year_roll["year"]), 2)


func test_total_resources_and_add_resource_capped() -> void:
	var events: Array = []
	_state.resources_changed.connect(func(_r: Dictionary) -> void: events.append(true))

	var starting_total: int = _state.get_total_resources()
	assert_eq(starting_total, 140, "Starting total should match sum of STARTING_RESOURCES")

	# Zero or negative cap / amount accepts nothing and emits no signal.
	assert_eq(_state.add_resource_capped(ValdornConstants.ResourceType.WOOD, 5, 0), 0)
	assert_eq(_state.add_resource_capped(ValdornConstants.ResourceType.WOOD, 0, 200), 0)
	assert_eq(events.size(), 0)

	# Partial clamp up to cap.
	var cap: int = starting_total + 3
	var accepted: int = _state.add_resource_capped(ValdornConstants.ResourceType.WOOD, 5, cap)
	assert_eq(accepted, 3)
	assert_eq(_state.get_total_resources(), cap)
	assert_eq(events.size(), 1)

	# Full storage accepts nothing and emits no redundant signal.
	assert_eq(_state.add_resource_capped(ValdornConstants.ResourceType.STONE, 5, cap), 0)
	assert_eq(_state.get_total_resources(), cap)
	assert_eq(events.size(), 1)


func test_clock_ticks_days_seasons_and_respects_pause() -> void:
	var season_events: Array = []
	_state.season_changed.connect(func(s: int, y: int) -> void:
		season_events.append({ "season": s, "year": y })
	)

	assert_eq(_state.get_total_food_meals(), 70, "40 Berries + 15 Bread * 2 = 70 meals")

	# Pause freezes clock progression.
	_state.set_time_scale(0.0)
	assert_eq(_state.tick_clock(ValdornConstants.SECONDS_PER_DAY * 3.0), 0)
	assert_eq(_state.day, 1)

	# 2x speed advances 1 full day in half SECONDS_PER_DAY.
	_state.set_time_scale(2.0)
	assert_eq(_state.tick_clock(ValdornConstants.SECONDS_PER_DAY * 0.5), 1)
	assert_eq(_state.day, 2)

	# Advance remaining 14 days to trigger Spring -> Summer transition.
	_state.set_time_scale(1.0)
	assert_eq(_state.tick_clock(ValdornConstants.SECONDS_PER_DAY * 14.0), 14)
	assert_eq(_state.season, ValdornConstants.Season.SUMMER)
	assert_eq(_state.day, 1)
	assert_eq(season_events.size(), 1)
	assert_eq(int(season_events[0]["season"]), int(ValdornConstants.Season.SUMMER))
