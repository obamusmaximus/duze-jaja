class_name CarryallLook
extends Node3D
## Visual only: the carryall's searchlights (`docs/mechanics/carryall.md`). In the air, searchlights under the hull
## sweep the ground below (`Searchlights`); set down (unloading, deployed, boarding) or on a pad they go out. Reads
## the `Carryall`; never changes it. Numbers from `CarryallStats`.

## Where each searchlight hangs, as a direction from the hull's middle (the hull point farthest that way): left and
## right of the belly, then front and back.
const SEARCHLIGHT_DIRS: Array[Vector3] = [Vector3(-0.8, -1.0, -0.2), Vector3(0.8, -1.0, -0.2),
	Vector3(0.0, -1.0, -0.9), Vector3(0.0, -1.0, 0.9)]

var _carryall: Carryall
var _stats: CarryallStats
var _frame: Node3D
var _hull: HullPoints
var _searchlights: Searchlights
## How lit the searchlights are, 0 to 1.
var _lit: float = 1.0
var _view_fade: float = 1.0


func setup(carryall: Carryall, frame: Node3D) -> void:
	_carryall = carryall
	_stats = carryall.stats
	_frame = frame
	_searchlights = Searchlights.new(frame, hash(carryall.unit.id)) # View only, so any seed will do.
	_stats.changed.connect(_rebuild)


## Dims the searchlights with the unit.
func set_view_fade(share: float) -> void:
	_view_fade = share


## Reads the hull's shape from `model` (null: a box from the unit's size) and hangs the lights on it.
func fit_to(model: Node3D) -> void:
	var body: UnitStats = _carryall.unit.stats
	_hull = HullPoints.new(_frame, model, Vector3(body.radius, body.height * 0.5, body.radius))
	_rebuild()


func _rebuild() -> void:
	_searchlights.clear()
	if _hull == null:
		return
	var points: Array[Vector3] = []
	for i: int in mini(_stats.searchlight_count, SEARCHLIGHT_DIRS.size()):
		points.append(_hull.support(SEARCHLIGHT_DIRS[i]))
	_searchlights.hang(points)


## In step with the physics tick, so the lights move with the interpolated airframe.
func _physics_process(delta: float) -> void:
	var landing: Landing = _carryall.unit.landing
	var flying: bool = not _carryall.is_set_down() and (landing == null or not landing.is_down())
	_lit = move_toward(_lit, 1.0 if flying else 0.0, delta / _stats.searchlight_fade_time)
	_searchlights.tune(_stats.searchlight_reach, _stats.searchlight_sweep, _stats.searchlight_angle_deg,
		_stats.searchlight_energy, _stats.searchlight_range, _stats.searchlight_beam_opacity)
	_searchlights.aim(delta, _lit, _view_fade, _carryall.unit)
