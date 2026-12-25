class_name ValdornConstants
extends RefCounted

## Core simulation constants and enums shared across Valdorn.

const TILE_SIZE: int = 16
const DEFAULT_MAP_WIDTH: int = 64
const DEFAULT_MAP_HEIGHT: int = 64
const DEFAULT_MAP_SEED: int = 1042
const DAYS_PER_SEASON: int = 15
const SEASONS_PER_YEAR: int = 4
const SECONDS_PER_DAY: float = 12.0

# World canvas z-index layers
const Z_GROUND: int = 0
const Z_FEATURES: int = 1
const Z_FLAT_BUILDINGS: int = 2
const Z_BUILDINGS: int = 3
const Z_VILLAGERS: int = 4
const Z_CURSOR: int = 10

enum Season {
	SPRING,
	SUMMER,
	AUTUMN,
	WINTER,
}

enum ResourceType {
	WOOD,
	STONE,
	FIREWOOD,
	BERRIES,
	WHEAT,
	BREAD,
}

enum TerrainType {
	GRASS,
	SHORE,
	FOREST,
	STONE_DEPOSIT,
	WATER,
	BERRY_BUSH,
}

enum BuildingType {
	KEEP,
	COTTAGE,
	WOODCUTTER,
	QUARRY,
	GATHERER,
	FARM,
	STORAGE,
	PATH,
	WOODSHED,
	BAKERY,
}

enum JobType {
	IDLE,
	BUILDER,
	WOODCUTTER,
	WOODSPLITTER,
	MINER,
	GATHERER,
	FARMER,
	BAKER,
}

const SEASON_NAMES: Dictionary = {
	Season.SPRING: "Spring",
	Season.SUMMER: "Summer",
	Season.AUTUMN: "Autumn",
	Season.WINTER: "Winter",
}

const SEASON_COLORS: Dictionary = {
	Season.SPRING: Color(0.56, 0.88, 0.50, 1.0),
	Season.SUMMER: Color(0.98, 0.84, 0.38, 1.0),
	Season.AUTUMN: Color(0.94, 0.58, 0.28, 1.0),
	Season.WINTER: Color(0.68, 0.86, 0.98, 1.0),
}

const RESOURCE_NAMES: Dictionary = {
	ResourceType.WOOD: "Wood",
	ResourceType.STONE: "Stone",
	ResourceType.FIREWOOD: "Firewood",
	ResourceType.BERRIES: "Berries",
	ResourceType.WHEAT: "Wheat",
	ResourceType.BREAD: "Bread",
}

const RESOURCE_SHORT_LABELS: Dictionary = {
	ResourceType.WOOD: "Wood",
	ResourceType.STONE: "Stone",
	ResourceType.FIREWOOD: "Firewood",
	ResourceType.BERRIES: "Berries",
	ResourceType.WHEAT: "Wheat",
	ResourceType.BREAD: "Bread",
}

const TERRAIN_NAMES: Dictionary = {
	TerrainType.GRASS: "Grass",
	TerrainType.SHORE: "Riverbank",
	TerrainType.FOREST: "Forest",
	TerrainType.STONE_DEPOSIT: "Stone Deposit",
	TerrainType.WATER: "Water",
	TerrainType.BERRY_BUSH: "Berry Bush",
}

const TERRAIN_RESOURCES: Dictionary = {
	TerrainType.FOREST: {
		"type": ResourceType.WOOD,
		"amount": 15,
	},
	TerrainType.STONE_DEPOSIT: {
		"type": ResourceType.STONE,
		"amount": 25,
	},
	TerrainType.BERRY_BUSH: {
		"type": ResourceType.BERRIES,
		"amount": 20,
	},
}

const JOB_NAMES: Dictionary = {
	JobType.IDLE: "Idle",
	JobType.BUILDER: "Builder",
	JobType.WOODCUTTER: "Woodcutter",
	JobType.WOODSPLITTER: "Splitter",
	JobType.MINER: "Miner",
	JobType.GATHERER: "Gatherer",
	JobType.FARMER: "Farmer",
	JobType.BAKER: "Baker",
}

const STARTING_RESOURCES: Dictionary = {
	ResourceType.WOOD: 40,
	ResourceType.STONE: 20,
	ResourceType.FIREWOOD: 25,
	ResourceType.BERRIES: 40,
	ResourceType.WHEAT: 0,
	ResourceType.BREAD: 15,
}
