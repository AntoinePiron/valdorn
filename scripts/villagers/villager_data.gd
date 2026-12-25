class_name VillagerData
extends RefCounted

## Runtime state of an autonomous Valdorn villager.

enum State {
	IDLE,
	MOVING_TO_WORK,
	WORKING,
	MOVING_TO_STORAGE,
	WANDERING,
}

var id: int
var villager_name: String
var job: ValdornConstants.JobType = ValdornConstants.JobType.IDLE
var state: State = State.IDLE
var position: Vector2 = Vector2.ZERO
var cell: Vector2i = Vector2i.ZERO
var path: Array[Vector2i] = []
var target_building_id: int = -1
var target_cell: Vector2i = Vector2i(-1, -1)
var work_timer: float = 0.0
var idle_timer: float = 0.0
var retry_timer: float = 0.0
var carry_type: int = -1
var carry_amount: int = 0
var hunger: float = 100.0
var warmth: float = 100.0
var facing_left: bool = false
var anim_time: float = 0.0


func _init(p_id: int, p_name: String, p_job: ValdornConstants.JobType, p_cell: Vector2i, p_pos: Vector2) -> void:
	id = p_id
	villager_name = p_name
	job = p_job
	cell = p_cell
	position = p_pos


func clear_task() -> void:
	path.clear()
	target_building_id = -1
	target_cell = Vector2i(-1, -1)
	work_timer = 0.0
	retry_timer = 0.0
	state = State.IDLE


func get_work_efficiency() -> float:
	if hunger <= 15.0 or warmth <= 15.0:
		return 0.5
	if hunger <= 40.0 or warmth <= 40.0:
		return 0.75
	return 1.0


func get_need_warning() -> String:
	if hunger <= 15.0:
		return "Starving"
	if warmth <= 15.0:
		return "Freezing"
	if hunger <= 40.0:
		return "Hungry"
	if warmth <= 40.0:
		return "Cold"
	return ""


func get_action_label() -> String:
	match state:
		State.IDLE:
			if carry_amount > 0 and carry_type >= 0:
				var held_name: String = ValdornConstants.RESOURCE_SHORT_LABELS.get(carry_type, "Goods")
				return "Holding %d %s" % [carry_amount, held_name]
			return "Idle"
		State.WANDERING:
			if carry_amount > 0 and carry_type >= 0:
				var held_name: String = ValdornConstants.RESOURCE_SHORT_LABELS.get(carry_type, "Goods")
				return "Holding %d %s" % [carry_amount, held_name]
			return "Wandering"
		State.MOVING_TO_WORK:
			return "Walking"
		State.MOVING_TO_STORAGE:
			if carry_type >= 0 and carry_amount > 0:
				var res_name: String = ValdornConstants.RESOURCE_SHORT_LABELS.get(carry_type, "Goods")
				return "Hauling %d %s" % [carry_amount, res_name]
			return "Returning"
		State.WORKING:
			match job:
				ValdornConstants.JobType.BUILDER:
					return "Building"
				ValdornConstants.JobType.WOODCUTTER:
					return "Chopping"
				ValdornConstants.JobType.WOODSPLITTER:
					return "Splitting"
				ValdornConstants.JobType.MINER:
					return "Mining"
				ValdornConstants.JobType.GATHERER:
					return "Foraging"
				ValdornConstants.JobType.FARMER:
					return "Farming"
				ValdornConstants.JobType.BAKER:
					return "Baking"
				_:
					return "Working"
	return "Idle"
