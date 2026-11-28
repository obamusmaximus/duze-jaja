class_name OperationStep
extends RefCounted
## One step of an operation as plain data (`docs/mechanics/operations.md`): what to do and where.

## `CAPTURE` and `GUARD` use the spot; `WAIT_GO` and `LAND` have none.
enum Kind { DELIVER, MOVE, ATTACK_MOVE, SCOUT, CAPTURE, GUARD, WAIT_GO, LAND }

var kind: Kind = Kind.MOVE
## The ground spot: the landing spot, destination, point to capture or place to guard.
var position := Vector3.ZERO


static func make(new_kind: Kind, at: Vector3 = Vector3.ZERO) -> OperationStep:
	var step := OperationStep.new()
	step.kind = new_kind
	step.position = at
	return step


## Whether a step of `of_kind` has a spot of its own on the map (wait and land don't).
static func has_spot(of_kind: Kind) -> bool:
	return of_kind != Kind.WAIT_GO and of_kind != Kind.LAND


func copy() -> OperationStep:
	return make(kind, position)


func same_as(other: OperationStep) -> bool:
	return kind == other.kind and position.is_equal_approx(other.position)


func kind_name() -> String:
	return String(Kind.keys()[kind]).to_lower()


func to_dict() -> Dictionary:
	return {"kind": kind_name(), "position": position}


static func from_dict(data: Dictionary) -> OperationStep:
	return make(Kind[String(data["kind"]).to_upper()] as Kind, data["position"])
