class_name BuildingInstance
extends RefCounted

## Runtime state of a single placed building or construction site.

enum CropStage {
	FALLOW,
	PLANTED,
	GROWING,
	RIPE,
}

var id: int
var type: ValdornConstants.BuildingType
var origin: Vector2i
var footprint: Vector2i
var is_constructed: bool
var work_done: float
var work_required: float
var crop_stage: CropStage = CropStage.FALLOW
var crop_progress: float = 0.0
var crop_yield: int = 0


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


func plant_crop() -> void:
	if not is_constructed or type != ValdornConstants.BuildingType.FARM:
		return
	crop_stage = CropStage.PLANTED
	crop_progress = 0.0
	crop_yield = 0


func grow_crop(amount: float, harvest_yield: int = 20) -> bool:
	if not is_constructed or type != ValdornConstants.BuildingType.FARM or amount <= 0.0:
		return false
	if crop_stage != CropStage.PLANTED and crop_stage != CropStage.GROWING:
		return false
	var prev_stage: CropStage = crop_stage
	crop_progress = clampf(crop_progress + amount, 0.0, 1.0)
	if crop_progress >= 1.0:
		crop_stage = CropStage.RIPE
		crop_yield = harvest_yield
	elif crop_progress >= 0.45:
		crop_stage = CropStage.GROWING
	return crop_stage != prev_stage


func harvest_crop(amount: int) -> int:
	if amount <= 0 or crop_stage != CropStage.RIPE or crop_yield <= 0:
		return 0
	var taken: int = mini(amount, crop_yield)
	crop_yield -= taken
	if crop_yield <= 0:
		crop_stage = CropStage.FALLOW
		crop_progress = 0.0
		crop_yield = 0
	return taken


func apply_frost() -> bool:
	if type != ValdornConstants.BuildingType.FARM or crop_stage == CropStage.FALLOW:
		return false
	crop_stage = CropStage.FALLOW
	crop_progress = 0.0
	crop_yield = 0
	return true


func get_crop_status_label() -> String:
	match crop_stage:
		CropStage.FALLOW:
			return "Fallow"
		CropStage.PLANTED:
			return "Planted %d%%" % int(round(crop_progress * 100.0))
		CropStage.GROWING:
			return "Growing %d%%" % int(round(crop_progress * 100.0))
		CropStage.RIPE:
			return "Ripe · %d Wheat" % crop_yield
	return "Fallow"
