class_name Operation
extends RefCounted
## One operation as data (`docs/mechanics/operations.md`): a name, ordered steps, the squads and squadrons assigned,
## and how far it has got. The squads share one current step: it moves on when every one that is on it (not paused or
## detached) is done with it. Changed only by `Operations`. Simulation.


## One assigned squad's part.
class Slot extends RefCounted:
	## The commander paused the operation for this squad: it holds until resumed.
	var paused: bool = false
	## A direct order took the squad off the operation until those orders are done (`waiting_on` all idle or gone);
	## then it rejoins at the current step.
	var detached: bool = false
	## The units (members, or carryalls holding the squad) whose direct orders a detached squad waits for.
	var waiting_on: PackedInt32Array = PackedInt32Array()
	## Unit id to the physics frame it was last given the current step's order.
	var sent: Dictionary = {}
	## It was aboard a hold during the current step, so a deliver step is done once it is out.
	var carried: bool = false

	## Paused or detached: the runner leaves it be and the step doesn't wait for it.
	func is_off() -> bool:
		return paused or detached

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


## How many of its squads are detached by direct orders.
func detached_count() -> int:
	var count: int = 0
	for each: Slot in slots.values():
		if each.detached:
			count += 1
	return count


## The squad is assigned and on the operation now (not paused, not detached).
func runs(squad_id: int) -> bool:
	var each: Slot = slot(squad_id)
	return each != null and not each.is_off()


func squad_ids() -> PackedInt32Array:
	return PackedInt32Array(slots.keys())


func slot(squad_id: int) -> Slot:
	return slots.get(squad_id)


func to_dict() -> Dictionary:
	var paused: Array = slots.keys().filter(func(key: int) -> bool: return slot(key).paused)
	var detached: Array = slots.keys().filter(func(key: int) -> bool: return slot(key).detached)
	return {
		"id": id, "team": team, "name": name, "step": step,
		"steps": steps.map(func(each: OperationStep) -> Dictionary: return each.to_dict()),
		"squads": Array(squad_ids()), "paused": paused, "detached": detached,
	}
