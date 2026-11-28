class_name MatchRules
extends Node
## How a match is won (`docs/mechanics/match.md`): one team holds every capture point at once. It notes the winner
## once and says so; the simulation runs on. Simulation: add it to the tree, then call `setup`. A playtest probe
## (event `match_won`).

signal playtest_event(event: StringName, data: Dictionary)
## `team` holds every point.
signal won(team: int)

## The winning team, or `CapturePoint.NOBODY` while the match is on.
var winner: int = CapturePoint.NOBODY

var _captures: CapturePoints
var _ticks: int = 0


func setup(captures: CapturePoints) -> void:
	_captures = captures
	captures.captured.connect(_on_captured)
	add_to_group(&"match_rules")
	add_to_group(&"playtest_probe")


## Match time so far, or when it was won.
func seconds() -> float:
	return float(_ticks) / Engine.physics_ticks_per_second


func _physics_process(_delta: float) -> void:
	if winner == CapturePoint.NOBODY:
		_ticks += 1


func _on_captured(point: CapturePoint) -> void:
	if winner != CapturePoint.NOBODY or point.owner == CapturePoint.NOBODY:
		return
	for other: CapturePoint in _captures.points:
		if other.owner != point.owner:
			return
	winner = point.owner
	playtest_event.emit(&"match_won", {"team": winner, "seconds": seconds()})
	won.emit(winner)
