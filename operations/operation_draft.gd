class_name OperationDraft
extends RefCounted
## An operation being planned (`docs/mechanics/operations.md`, "The map"): plain data the planner edits freely, then
## sends whole as one `Order.save_operation`. Nothing here touches the match, so the in-match map and the preparation
## phase share it. An id of 0 is a new operation; `to_order` reads the id back once saved.

signal changed

var id: int = 0
var team: int = 0
var name: String = ""
var steps: Array[OperationStep] = []
var squad_ids := PackedInt32Array()


static func blank(of_team: int) -> OperationDraft:
	var draft := OperationDraft.new()
	draft.team = of_team
	return draft


## A copy of a live operation to edit; the operation itself is untouched until the draft is saved.
static func of(operation: Operation) -> OperationDraft:
	var draft := OperationDraft.new()
	draft.id = operation.id
	draft.team = operation.team
	draft.name = operation.name
	draft.steps.assign(operation.steps.map(func(each: OperationStep) -> OperationStep: return each.copy()))
	draft.squad_ids = operation.squad_ids().duplicate()
	return draft


func is_savable() -> bool:
	return not steps.is_empty()


## The order that saves it (`CommandIssuer.issue` writes a new operation's id back on the order).
func to_order() -> Order:
	return Order.save_operation(team, id, name, steps, squad_ids)


## Inserts `step` at `index` (clamped; -1 or past the end appends). Returns where it went.
func insert_step(step: OperationStep, index: int = -1) -> int:
	var at: int = steps.size() if index < 0 else mini(index, steps.size())
	steps.insert(at, step)
	changed.emit()
	return at


func remove_step(index: int) -> void:
	if index >= 0 and index < steps.size():
		steps.remove_at(index)
		changed.emit()


func move_step(index: int, to: Vector3) -> void:
	if index >= 0 and index < steps.size() and OperationStep.has_spot(steps[index].kind):
		steps[index].position = to
		changed.emit()


func set_kind(index: int, kind: OperationStep.Kind) -> void:
	if index >= 0 and index < steps.size():
		steps[index].kind = kind
		changed.emit()


## Moves step `index` one place up (-1) or down (+1) the list. Returns its new index.
func shift_step(index: int, by: int) -> int:
	var to: int = index + by
	if index < 0 or index >= steps.size() or to < 0 or to >= steps.size():
		return index
	var step: OperationStep = steps[index]
	steps[index] = steps[to]
	steps[to] = step
	changed.emit()
	return to


func rename(new_name: String) -> void:
	if new_name != name:
		name = new_name
		changed.emit()


func has_squad(squad_id: int) -> bool:
	return squad_ids.has(squad_id)


func toggle_squad(squad_id: int) -> void:
	var at: int = squad_ids.find(squad_id)
	if at >= 0:
		squad_ids.remove_at(at)
	else:
		squad_ids.append(squad_id)
	changed.emit()


func add_squads(ids: PackedInt32Array) -> void:
	var added: bool = false
	for squad_id: int in ids:
		if not squad_ids.has(squad_id):
			squad_ids.append(squad_id)
			added = true
	if added:
		changed.emit()


## Where step `index` happens on the map: its own spot, or for a wait or land step the spot of the last step before it
## that has one. `Vector3.INF` when there is none.
func spot_of(index: int) -> Vector3:
	for i: int in range(mini(index, steps.size() - 1), -1, -1):
		if OperationStep.has_spot(steps[i].kind):
			return steps[i].position
	return Vector3.INF
