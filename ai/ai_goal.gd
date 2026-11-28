class_name AiGoal
extends RefCounted
## One thing an AI commander is working on (`docs/mechanics/ai.md`), carried out as one operation it owns: hold a
## threatened own point, or push one target. Plain data, changed by `AiArmy`. Simulation.

enum Kind { HOLD, PUSH }
## A push gathers at its staging spot, then attacks on the go; a hold reinforces. Done and failed goals are dropped.
enum State { GATHER, ATTACK, HOLDING, DONE, FAILED }

var id: int = 0
var kind: Kind = Kind.HOLD
var state: State = State.HOLDING
## The capture point index it is about.
var point: int = -1
var point_name: String = ""
var score: float = 0.0
var reason: String = ""
var operation_id: int = 0
var squad_ids := PackedInt32Array()
## Where a push gathers (its staging spot); the point itself for a hold.
var staging := Vector3.ZERO
## The own point a push sets out from (-1 for a straight carryall drop).
var from_point: int = -1
## Strength it wants there, and what it has: all assigned (hold, attack) or gathered at the staging spot (gather).
var need: float = 0.0
var have: float = 0.0
## Match seconds it was made, entered its state, and (hold) last saw the point out of danger.
var started: float = 0.0
var state_since: float = 0.0
var calm_since: float = -1.0


func kind_name() -> String:
	return String(Kind.keys()[kind])


func state_name() -> String:
	return String(State.keys()[state])


func is_active() -> bool:
	return state != State.DONE and state != State.FAILED


func to_dict() -> Dictionary:
	return {"id": id, "kind": kind_name(), "state": state_name(), "point": point_name, "score": snappedf(score, 0.1),
			"need": roundi(need), "have": roundi(have), "squads": Array(squad_ids), "operation": operation_id,
			"reason": reason}
