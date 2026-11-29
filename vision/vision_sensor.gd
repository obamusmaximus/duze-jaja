class_name VisionSensor
extends RefCounted
## A sensor that is not a unit: an airfield's or a mothership's, or a capture point's radar tower (`RadarTower`). It
## reads its place and numbers live, so a moved mothership or a retuned range applies at once. Its `team` may change
## during a match (a tower whose point flips); a sensor of no team (`CapturePoint.NOBODY`) sees for nobody.
## Subclasses narrow what it sees through the methods below. Simulation.

var team: int
var body: Node3D
## Returns the range against signature 1, metres.
var _range: Callable
## Returns how far above `body` it looks from, metres.
var _height: Callable


func _init(owner_team: int, node: Node3D, sensor_range: Callable, eye_height: Callable) -> void:
	team = owner_team
	body = node
	_range = sensor_range
	_height = eye_height


func reach() -> float:
	return _range.call()


func eye() -> Vector3:
	return body.global_position + Vector3.UP * float(_height.call())


## Whether it can detect units of `type` at all.
func spots(_type: UnitStats) -> bool:
	return true


## The longest range it detects at, given the match's usual cap.
func max_range(usual: float) -> float:
	return usual


## Metres between line-of-sight samples, given the usual step.
func sight_step(usual: float) -> float:
	return usual


## It looks at a unit it doesn't already see only every this many of that unit's checks (a radar's sweep).
func sweep_checks() -> int:
	return 1


## Whether it counts toward watched ground (coverage), which assumes a standing target of signature 1.
func watches_ground() -> bool:
	return true
