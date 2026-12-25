class_name SeasonEffects
extends Control

## Subtle pixel-art seasonal atmospheric particles (falling autumn leaves & winter snow).

const WINTER_COUNT: int = 58
const AUTUMN_COUNT: int = 24

const SNOW_COLORS: Array[Color] = [
	Color(0.96, 0.98, 1.0, 0.88),
	Color(0.84, 0.91, 0.99, 0.72),
]

const LEAF_COLORS: Array[Color] = [
	Color(0.92, 0.56, 0.22, 0.85),
	Color(0.86, 0.36, 0.20, 0.82),
	Color(0.96, 0.76, 0.30, 0.84),
]

var current_season: ValdornConstants.Season = ValdornConstants.Season.SPRING
var _particles: Array[Dictionary] = []
var _rng: RandomNumberGenerator = RandomNumberGenerator.new()
var _bounds: Vector2 = Vector2(1280.0, 720.0)


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_rng.seed = 4042
	_rebuild_particles()


func set_season(season: ValdornConstants.Season) -> void:
	if current_season == season:
		return
	current_season = season
	_rebuild_particles()
	queue_redraw()


func _rebuild_particles() -> void:
	_particles.clear()
	var view_size: Vector2 = size if size.x > 1.0 and size.y > 1.0 else _bounds
	_bounds = view_size
	var count: int = 0
	if current_season == ValdornConstants.Season.WINTER:
		count = WINTER_COUNT
	elif current_season == ValdornConstants.Season.AUTUMN:
		count = AUTUMN_COUNT

	for _i: int in range(count):
		var is_winter: bool = current_season == ValdornConstants.Season.WINTER
		var vel := Vector2(
			_rng.randf_range(-24.0, -8.0) if is_winter else _rng.randf_range(-28.0, 10.0),
			_rng.randf_range(28.0, 56.0) if is_winter else _rng.randf_range(18.0, 36.0)
		)
		var p_size: float = 3.0 if (_rng.randf() < 0.32 and is_winter) else 2.0
		_particles.append({
			"pos": Vector2(_rng.randf_range(0.0, view_size.x), _rng.randf_range(0.0, view_size.y)),
			"vel": vel,
			"size": p_size,
			"color_idx": _rng.randi_range(0, 1 if is_winter else 2),
		})


func _process(delta: float) -> void:
	if _particles.is_empty():
		return
	var gs: Node = get_node_or_null("/root/GameState")
	if gs != null and bool(gs.is_paused):
		return
	var mult: float = minf(float(gs.time_scale), 2.5) if gs != null else 1.0
	step_particles(delta * mult)


func step_particles(delta: float) -> void:
	if delta <= 0.0 or _particles.is_empty():
		return
	var view_size: Vector2 = size if size.x > 1.0 and size.y > 1.0 else _bounds
	_bounds = view_size
	for p: Dictionary in _particles:
		var pos: Vector2 = p["pos"]
		var vel: Vector2 = p["vel"]
		pos += vel * delta
		if pos.y > view_size.y + 4.0:
			pos.y = -4.0
			pos.x = _rng.randf_range(0.0, view_size.x)
		if pos.x < -6.0:
			pos.x = view_size.x + 4.0
		elif pos.x > view_size.x + 6.0:
			pos.x = -4.0
		p["pos"] = pos
	queue_redraw()


func _draw() -> void:
	if _particles.is_empty():
		return
	var palette: Array[Color] = SNOW_COLORS if current_season == ValdornConstants.Season.WINTER else LEAF_COLORS
	for p: Dictionary in _particles:
		var pos: Vector2 = (p["pos"] as Vector2).round()
		var s: float = float(p["size"])
		var color: Color = palette[int(p["color_idx"]) % palette.size()]
		draw_rect(Rect2(pos, Vector2(s, s)), color, true)
