class_name SurvivalSystem
extends RefCounted

## Handles daily seasonal crop ticks, village food consumption, heating, warmth, and shortage alerts.

const FOOD_HUNGER_RECOVERY: float = 30.0
const FOOD_HUNGER_DECAY: float = 22.0
const WARMTH_RECOVERY_MILD: float = 35.0
const WARMTH_RECOVERY_HEATED: float = 25.0
const WARMTH_DECAY_WINTER: float = 24.0
const WARMTH_DECAY_AUTUMN: float = 10.0
const WARMTH_DECAY_UNHOUSED: float = 15.0
const WINTER_FIREWOOD_PER_DWELLING: int = 2
const MAX_ALERTS: int = 4


func process_day(
	game_state: Node,
	building_manager: BuildingManager,
	villager_manager: VillagerManager
) -> Dictionary:
	if game_state == null or building_manager == null or villager_manager == null:
		return {}

	var season: ValdornConstants.Season = game_state.season

	# 1. Seasonal farm growth or winter frost reset.
	if season == ValdornConstants.Season.WINTER:
		building_manager.apply_winter_frost()
	else:
		building_manager.advance_farm_growth(season)

	var pop: int = villager_manager.get_population()
	var villager_list: Array = villager_manager.villagers.values()

	# 2. Daily food consumption (1 Bread = 2 meals, 1 Berry = 1 meal; prefer Bread first).
	var avail_bread: int = int(game_state.get_resource(ValdornConstants.ResourceType.BREAD))
	var avail_berries: int = int(game_state.get_resource(ValdornConstants.ResourceType.BERRIES))
	var bread_used: int = mini(avail_bread, pop / 2)
	var remaining_unfed: int = maxi(0, pop - bread_used * 2)
	if remaining_unfed == 1 and avail_berries == 0 and avail_bread > bread_used:
		bread_used += 1
		remaining_unfed = 0
	var berries_used: int = mini(avail_berries, remaining_unfed)
	var fed: int = mini(pop, bread_used * 2 + berries_used)

	var food_cost: Dictionary = {}
	if bread_used > 0:
		food_cost[ValdornConstants.ResourceType.BREAD] = bread_used
	if berries_used > 0:
		food_cost[ValdornConstants.ResourceType.BERRIES] = berries_used
	if not food_cost.is_empty():
		game_state.spend(food_cost)

	for i: int in range(villager_list.size()):
		var v: VillagerData = villager_list[i]
		if i < fed:
			v.hunger = clampf(v.hunger + FOOD_HUNGER_RECOVERY, 0.0, 100.0)
		else:
			v.hunger = clampf(v.hunger - FOOD_HUNGER_DECAY, 0.0, 100.0)

	# 3. Heating & warmth based on season and occupied dwellings.
	var dwellings: int = building_manager.get_dwelling_count()
	var occupied_dwellings: int = _get_occupied_dwellings(pop, dwellings)
	var firewood_needed: int = 0
	if season == ValdornConstants.Season.AUTUMN:
		firewood_needed = int(ceil(float(occupied_dwellings) * 0.5))
	elif season == ValdornConstants.Season.WINTER:
		firewood_needed = occupied_dwellings * WINTER_FIREWOOD_PER_DWELLING

	var fw_used: int = 0
	if firewood_needed <= 0:
		for v_var: Variant in villager_list:
			var v: VillagerData = v_var
			v.warmth = clampf(v.warmth + WARMTH_RECOVERY_MILD, 0.0, 100.0)
	else:
		var avail_fw: int = int(game_state.get_resource(ValdornConstants.ResourceType.FIREWOOD))
		fw_used = mini(avail_fw, firewood_needed)
		if fw_used > 0:
			game_state.spend({ ValdornConstants.ResourceType.FIREWOOD: fw_used })
		var heated_ratio: float = float(fw_used) / float(firewood_needed)
		var housing_cap: int = building_manager.get_housing_capacity()
		var cold_decay: float = WARMTH_DECAY_WINTER if season == ValdornConstants.Season.WINTER else WARMTH_DECAY_AUTUMN

		for i: int in range(villager_list.size()):
			var v: VillagerData = villager_list[i]
			if i >= housing_cap and season == ValdornConstants.Season.WINTER:
				v.warmth = clampf(v.warmth - WARMTH_DECAY_UNHOUSED, 0.0, 100.0)
			elif heated_ratio >= 1.0:
				v.warmth = clampf(v.warmth + WARMTH_RECOVERY_HEATED, 0.0, 100.0)
			else:
				v.warmth = clampf(v.warmth - cold_decay * (1.0 - heated_ratio), 0.0, 100.0)

	return {
		"fed": fed,
		"unfed": pop - fed,
		"bread_used": bread_used,
		"berries_used": berries_used,
		"firewood_used": fw_used,
		"firewood_needed": firewood_needed,
	}


func evaluate_alerts(
	game_state: Node,
	building_manager: BuildingManager,
	villager_manager: VillagerManager
) -> Array[Dictionary]:
	var alerts: Array[Dictionary] = []
	if game_state == null or building_manager == null or villager_manager == null:
		return alerts

	var pop: int = villager_manager.get_population()
	var meals: int = int(game_state.get_total_food_meals())
	var fw: int = int(game_state.get_resource(ValdornConstants.ResourceType.FIREWOOD))
	var season: ValdornConstants.Season = game_state.season
	var occupied_dwellings: int = _get_occupied_dwellings(pop, building_manager.get_dwelling_count())

	var freezing: int = 0
	var hungry: int = 0
	for v: VillagerData in villager_manager.villagers.values():
		if v.warmth <= 30.0:
			freezing += 1
		if v.hunger <= 30.0:
			hungry += 1

	if freezing > 0:
		alerts.append({
			"id": "villagers_freezing",
			"severity": "danger",
			"text": "%d villager%s freezing!" % [freezing, "s" if freezing > 1 else ""],
		})
	if hungry > 0:
		alerts.append({
			"id": "villagers_hungry",
			"severity": "danger",
			"text": "%d villager%s hungry!" % [hungry, "s" if hungry > 1 else ""],
		})

	if pop > 0 and meals == 0:
		alerts.append({
			"id": "food_empty",
			"severity": "danger",
			"text": "No food! Gather berries or bake bread",
		})
	elif pop > 0 and meals < pop * 5:
		alerts.append({
			"id": "food_low",
			"severity": "warn",
			"text": "Low food (~%d days left)" % int(meals / pop),
		})

	if season == ValdornConstants.Season.AUTUMN or season == ValdornConstants.Season.WINTER:
		if fw == 0:
			alerts.append({
				"id": "firewood_empty",
				"severity": "danger",
				"text": "No firewood! Build a Woodshed",
			})
		elif fw < occupied_dwellings * 10:
			alerts.append({
				"id": "firewood_low",
				"severity": "warn",
				"text": "Low firewood (%d)" % fw,
			})

	var storage_cap: int = building_manager.get_storage_capacity()
	var total_res: int = int(game_state.get_total_resources())
	if storage_cap > 0 and total_res >= storage_cap:
		alerts.append({
			"id": "storage_full",
			"severity": "warn",
			"text": "Storage full (%d/%d)" % [total_res, storage_cap],
		})

	if alerts.size() > MAX_ALERTS:
		alerts.resize(MAX_ALERTS)
	return alerts


func _get_occupied_dwellings(pop: int, dwellings: int) -> int:
	if pop <= 0 or dwellings <= 0:
		return 0
	return maxi(1, mini(dwellings, int(ceil(float(pop) / 4.0))))
