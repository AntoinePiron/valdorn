class_name BuildingInstance
extends RefCounted

## Runtime state of a single placed building or construction site.

var id: int
var type: ValdornConstants.BuildingType
var origin: Vector2i
var footprint: Vector2i
var is_constructed: bool
var work_done: float
var work_required: float


func _init(
	p_id: int,
	p_type: ValdornConstants.BuildingType,
	p_origin: Vector2i,
	p_footprint: Vector2i,
	p_work_required: float,
	p_start_completed: bool = false
) -> void:
	id = p_id
	type = p_type
	origin = p_origin
	footprint = p_footprint
	work_required = maxf(0.0, p_work_required)
	if p_start_completed or work_required <= 0.0:
		is_constructed = true
		work_done = work_required
	else:
		is_constructed = false
		work_done = 0.0


func get_occupied_cells() -> Array[Vector2i]:
	var cells: Array[Vector2i] = []
	for dy: int in range(footprint.y):
		for dx: int in range(footprint.x):
			cells.append(origin + Vector2i(dx, dy))
	return cells


func get_progress_ratio() -> float:
	if is_constructed or work_required <= 0.0:
		return 1.0
	return clampf(work_done / work_required, 0.0, 1.0)


func add_work(amount: float) -> bool:
	if is_constructed or amount <= 0.0:
		return false
	work_done = minf(work_required, work_done + amount)
	if work_done >= work_required:
		is_constructed = true
		return true
	return false
