class_name Operation
extends RefCounted
## One operation as data (`docs/mechanics/operations.md`): a name, ordered steps, the squads and squadrons assigned,
## and how far it has got. The squads share one current step: it moves on when every one that isn't paused is done
## with it. Changed only by `Operations`. Simulation.


## One assigned squad's part.
class Slot extends RefCounted:
	## A direct order, or the commander, stopped the operation for this squad.
	var paused: bool = false
	## Unit id to the physics frame it was last given the current step's order.
	var sent: Dictionary = {}
	## It was aboard a hold during the current step, so a deliver step is done once it is out.
	var carried: bool = false

	func restart() -> void:
		sent.clear()
		carried = false


var id: int = 0
var team: int = 0
var name: String = ""
var steps: Array[OperationStep] = []
## The current step's index; `steps.size()` once done.
var step: int = 0
## The commander gave the go for the current step.
var go: bool = false
## Squad id to its `Slot`, in the order assigned.
var slots: Dictionary = {}


func is_done() -> bool:
	return step >= steps.size()


## The current step, or null once done.
func current() -> OperationStep:
	return null if is_done() else steps[step]


## Whether the current step ends only on the commander's go.
func waits_for_go() -> bool:
	var now: OperationStep = current()
	return now != null and now.kind in [OperationStep.Kind.WAIT_GO, OperationStep.Kind.GUARD]


## Every assigned squad is paused (false with none assigned).
func all_paused() -> bool:
	if slots.is_empty():
		return false
	for each: Slot in slots.values():
		if not each.paused:
			return false
	return true


func squad_ids() -> PackedInt32Array:
	return PackedInt32Array(slots.keys())


func slot(squad_id: int) -> Slot:
	return slots.get(squad_id)


func to_dict() -> Dictionary:
	var paused: Array = slots.keys().filter(func(key: int) -> bool: return slot(key).paused)
	return {
		"id": id, "team": team, "name": name, "step": step,
		"steps": steps.map(func(each: OperationStep) -> Dictionary: return each.to_dict()),
		"squads": Array(squad_ids()), "paused": paused,
	}
