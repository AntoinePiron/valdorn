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
	Season.SPRING: "Printemps",
	Season.SUMMER: "Été",
	Season.AUTUMN: "Automne",
	Season.WINTER: "Hiver",
}

const RESOURCE_NAMES: Dictionary = {
	ResourceType.WOOD: "Bois",
	ResourceType.STONE: "Pierre",
	ResourceType.FIREWOOD: "Bois de chauffage",
	ResourceType.BERRIES: "Baies",
	ResourceType.WHEAT: "Blé",
	ResourceType.BREAD: "Pain",
}

const RESOURCE_SHORT_LABELS: Dictionary = {
	ResourceType.WOOD: "Bois",
	ResourceType.STONE: "Pierre",
	ResourceType.FIREWOOD: "Chauffage",
	ResourceType.BERRIES: "Baies",
	ResourceType.WHEAT: "Blé",
	ResourceType.BREAD: "Pain",
}

const TERRAIN_NAMES: Dictionary = {
	TerrainType.GRASS: "Prairie",
	TerrainType.FOREST: "Forêt",
	TerrainType.STONE_DEPOSIT: "Gisement de pierre",
	TerrainType.WATER: "Eau",
	TerrainType.BERRY_BUSH: "Buisson de baies",
}

const JOB_NAMES: Dictionary = {
	JobType.IDLE: "Libre",
	JobType.BUILDER: "Bâtisseur",
	JobType.WOODCUTTER: "Bûcheron",
	JobType.MINER: "Mineur",
	JobType.GATHERER: "Cueilleur",
	JobType.FARMER: "Fermier",
	JobType.BAKER: "Boulanger",
}

const STARTING_RESOURCES: Dictionary = {
	ResourceType.WOOD: 40,
	ResourceType.STONE: 20,
	ResourceType.FIREWOOD: 25,
	ResourceType.BERRIES: 40,
	ResourceType.WHEAT: 0,
	ResourceType.BREAD: 15,
}
