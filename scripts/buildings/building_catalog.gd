class_name BuildingCatalog
extends RefCounted

## Data-driven catalog defining every building's footprint, cost, stats, and atlas region.

const FARM_STAGE_REGIONS: Dictionary = {
	BuildingInstance.CropStage.FALLOW: Rect2i(64, 64, 32, 32),
	BuildingInstance.CropStage.PLANTED: Rect2i(96, 64, 32, 32),
	BuildingInstance.CropStage.GROWING: Rect2i(0, 32, 32, 32),
	BuildingInstance.CropStage.RIPE: Rect2i(128, 64, 32, 32),
}

const DEFINITIONS: Dictionary = {
	ValdornConstants.BuildingType.KEEP: {
		"name": "Keep",
		"hotkey": "",
		"footprint": Vector2i(2, 2),
		"cost": {},
		"work_required": 0.0,
		"housing": 4,
		"storage": 200,
		"walkable": false,
		"z_index": ValdornConstants.Z_BUILDINGS,
		"buildable_in_menu": false,
		"atlas_region": Rect2i(0, 0, 32, 32),
		"description": "Village center (+4 housing, +200 storage)",
	},
	ValdornConstants.BuildingType.COTTAGE: {
		"name": "Cottage",
		"hotkey": "1",
		"footprint": Vector2i(2, 2),
		"cost": {
			ValdornConstants.ResourceType.WOOD: 10,
			ValdornConstants.ResourceType.STONE: 4,
		},
		"work_required": 40.0,
		"housing": 4,
		"storage": 0,
		"walkable": false,
		"z_index": ValdornConstants.Z_BUILDINGS,
		"buildable_in_menu": true,
		"atlas_region": Rect2i(32, 0, 32, 32),
		"description": "+4 Housing capacity",
	},
	ValdornConstants.BuildingType.WOODCUTTER: {
		"name": "Woodcutter",
		"hotkey": "2",
		"footprint": Vector2i(2, 2),
		"cost": {
			ValdornConstants.ResourceType.WOOD: 8,
		},
		"work_required": 35.0,
		"housing": 0,
		"storage": 0,
		"walkable": false,
		"z_index": ValdornConstants.Z_BUILDINGS,
		"buildable_in_menu": true,
		"atlas_region": Rect2i(64, 0, 32, 32),
		"description": "Harvests nearby forest wood",
	},
	ValdornConstants.BuildingType.QUARRY: {
		"name": "Quarry",
		"hotkey": "3",
		"footprint": Vector2i(2, 2),
		"cost": {
			ValdornConstants.ResourceType.WOOD: 10,
			ValdornConstants.ResourceType.STONE: 4,
		},
		"work_required": 50.0,
		"housing": 0,
		"storage": 0,
		"walkable": false,
		"z_index": ValdornConstants.Z_BUILDINGS,
		"buildable_in_menu": true,
		"atlas_region": Rect2i(96, 0, 32, 32),
		"description": "Extracts stone from deposits",
	},
	ValdornConstants.BuildingType.GATHERER: {
		"name": "Gatherer",
		"hotkey": "4",
		"footprint": Vector2i(1, 1),
		"cost": {
			ValdornConstants.ResourceType.WOOD: 6,
		},
		"work_required": 25.0,
		"housing": 0,
		"storage": 0,
		"walkable": false,
		"z_index": ValdornConstants.Z_BUILDINGS,
		"buildable_in_menu": true,
		"atlas_region": Rect2i(64, 32, 16, 16),
		"description": "Gathers berries from bushes",
	},
	ValdornConstants.BuildingType.FARM: {
		"name": "Wheat Farm",
		"button_label": "Farm",
		"hotkey": "5",
		"footprint": Vector2i(2, 2),
		"cost": {
			ValdornConstants.ResourceType.WOOD: 6,
		},
		"work_required": 25.0,
		"housing": 0,
		"storage": 0,
		"walkable": true,
		"z_index": ValdornConstants.Z_FLAT_BUILDINGS,
		"buildable_in_menu": true,
		"atlas_region": Rect2i(0, 32, 32, 32),
		"description": "Grows seasonal wheat crops",
	},
	ValdornConstants.BuildingType.STORAGE: {
		"name": "Storage",
		"hotkey": "6",
		"footprint": Vector2i(2, 1),
		"cost": {
			ValdornConstants.ResourceType.WOOD: 12,
			ValdornConstants.ResourceType.STONE: 6,
		},
		"work_required": 40.0,
		"housing": 0,
		"storage": 150,
		"walkable": false,
		"z_index": ValdornConstants.Z_BUILDINGS,
		"buildable_in_menu": true,
		"atlas_region": Rect2i(32, 32, 32, 16),
		"description": "+150 Storage capacity",
	},
	ValdornConstants.BuildingType.PATH: {
		"name": "Stone Path",
		"button_label": "Path",
		"hotkey": "7",
		"footprint": Vector2i(1, 1),
		"cost": {
			ValdornConstants.ResourceType.STONE: 1,
		},
		"work_required": 0.0,
		"housing": 0,
		"storage": 0,
		"walkable": true,
		"z_index": ValdornConstants.Z_FLAT_BUILDINGS,
		"buildable_in_menu": true,
		"atlas_region": Rect2i(80, 32, 16, 16),
		"description": "Speeds up villager movement",
	},
	ValdornConstants.BuildingType.WOODSHED: {
		"name": "Woodshed",
		"hotkey": "8",
		"footprint": Vector2i(2, 1),
		"cost": {
			ValdornConstants.ResourceType.WOOD: 8,
			ValdornConstants.ResourceType.STONE: 2,
		},
		"work_required": 30.0,
		"housing": 0,
		"storage": 0,
		"walkable": false,
		"z_index": ValdornConstants.Z_BUILDINGS,
		"buildable_in_menu": true,
		"atlas_region": Rect2i(32, 64, 32, 16),
		"description": "Splits wood into firewood (2 Wood -> 4 Firewood)",
	},
	ValdornConstants.BuildingType.BAKERY: {
		"name": "Bakery",
		"hotkey": "9",
		"footprint": Vector2i(2, 2),
		"cost": {
			ValdornConstants.ResourceType.WOOD: 10,
			ValdornConstants.ResourceType.STONE: 8,
		},
		"work_required": 45.0,
		"housing": 0,
		"storage": 0,
		"walkable": false,
		"z_index": ValdornConstants.Z_BUILDINGS,
		"buildable_in_menu": true,
		"atlas_region": Rect2i(0, 64, 32, 32),
		"description": "Bakes wheat into hearty bread (2 Wheat -> 4 Bread)",
	},
}

const BUILD_MENU_ORDER: Array[ValdornConstants.BuildingType] = [
	ValdornConstants.BuildingType.COTTAGE,
	ValdornConstants.BuildingType.WOODCUTTER,
	ValdornConstants.BuildingType.QUARRY,
	ValdornConstants.BuildingType.GATHERER,
	ValdornConstants.BuildingType.FARM,
	ValdornConstants.BuildingType.STORAGE,
	ValdornConstants.BuildingType.PATH,
	ValdornConstants.BuildingType.WOODSHED,
	ValdornConstants.BuildingType.BAKERY,
]


static func get_definition(type: ValdornConstants.BuildingType) -> Dictionary:
	return DEFINITIONS.get(type, {})


static func get_build_menu_types() -> Array[ValdornConstants.BuildingType]:
	return BUILD_MENU_ORDER


static func get_construction_region(footprint: Vector2i) -> Rect2i:
	if footprint == Vector2i(2, 2):
		return Rect2i(96, 32, 32, 32)
	elif footprint == Vector2i(2, 1):
		return Rect2i(32, 48, 32, 16)
	elif footprint == Vector2i(1, 1):
		return Rect2i(64, 48, 16, 16)
	push_warning("BuildingCatalog: no construction sprite for footprint %s, falling back to 1x1" % str(footprint))
	return Rect2i(64, 48, 16, 16)


static func compute_refund(type: ValdornConstants.BuildingType, refund_ratio: float) -> Dictionary:
	var def: Dictionary = get_definition(type)
	var cost: Dictionary = def.get("cost", {})
	var refunds: Dictionary = {}
	if refund_ratio <= 0.0:
		return refunds
	for res_type: Variant in cost.keys():
		var amount: int = int(floor(float(cost[res_type]) * refund_ratio))
		if amount > 0:
			refunds[res_type] = amount
	return refunds


static func compute_instance_refund(instance: BuildingInstance, default_ratio: float = 0.5) -> Dictionary:
	if instance == null:
		return {}
	# Untouched construction sites refund 100% of spent materials.
	var ratio: float = 1.0 if (not instance.is_constructed and instance.work_done <= 0.0) else default_ratio
	return compute_refund(instance.type, ratio)


static func format_cost(cost: Dictionary) -> String:
	if cost.is_empty():
		return "Free"
	var parts: PackedStringArray = []
	for res_type: Variant in cost.keys():
		var label: String = ValdornConstants.RESOURCE_SHORT_LABELS.get(res_type, "?")
		parts.append("%d %s" % [int(cost[res_type]), label])
	return ", ".join(parts)
