class_name CapturePoint
extends RefCounted
## One capture point as data (`docs/mechanics/capture.md`): where it is, who owns it, how far a capture has got, and
## which teams have found its bubble. Changed only by `CapturePoints`. Simulation.

## No team.
const NOBODY: int = -1

var name: String
## Its middle, on the ground or the sea.
var position := Vector3.ZERO
## The owning team, or `NOBODY`.
var owner: int = NOBODY
## The team whose unfinished capture `progress` is, or `NOBODY`.
var capturer: int = NOBODY
## 0 to 1.
var progress: float = 0.0
## Teams that know of the owner's bubble: the owner, and each enemy that has had line of sight to it. A team that has
## found it keeps knowing until the point changes hands.
var found_by: Dictionary = {}
## Its radar tower: a sensor of the owner's (`CapturePoints` keeps its team in step).
var tower: RadarTower
## Team to the index of its next observer to try (`CapturePoints`).
var search_from: Dictionary = {}


func _init(point_name: String, at: Vector3) -> void:
	name = point_name
	position = at


## Whether `at` lies within `radius` of the middle (flat distance).
func covers(at: Vector3, radius: float) -> bool:
	return Vector2(at.x - position.x, at.z - position.z).length_squared() <= radius * radius


## The owner as `team` knows it: its own, or an enemy whose bubble it has found; else `NOBODY`.
func owner_known_to(team: int) -> int:
	return owner if owner != NOBODY and found_by.has(team) else NOBODY
