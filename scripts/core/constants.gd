class_name ValdornConstants
extends RefCounted

## Core simulation constants and enums shared across Valdorn.

const TILE_SIZE: int = 16
const DAYS_PER_SEASON: int = 15
const SEASONS_PER_YEAR: int = 4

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
	FOREST,
	STONE_DEPOSIT,
	WATER,
	BERRY_BUSH,
}

enum JobType {
	IDLE,
	BUILDER,
	WOODCUTTER,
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
	TerrainType.FOREST: "Forest",
	TerrainType.STONE_DEPOSIT: "Stone Deposit",
	TerrainType.WATER: "Water",
	TerrainType.BERRY_BUSH: "Berry Bush",
}

const JOB_NAMES: Dictionary = {
	JobType.IDLE: "Idle",
	JobType.BUILDER: "Builder",
	JobType.WOODCUTTER: "Woodcutter",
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
