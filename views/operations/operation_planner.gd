class_name OperationPlanner
extends RefCounted
## The operations map's view state (`docs/mechanics/operations.md`, "The map"): the draft being edited (null: just
## looking), the operation picked in the list, the step picked in the draft, the step kind the next map click adds, the
## route helper switch and a one-line hint. Shared by the operations panel (`OperationsModule`) and the map
## (`OperationMap`, `OperationOverlay`). The simulation never reads it; saving goes out as an order.

## The open draft, the picked operation or step, the armed kind or the route switch changed.
signal changed
## The hint text changed.
signal hinted(text: String)

var draft: OperationDraft
## The operation picked in the list (0: none). While editing, the edited one.
var picked_id: int = 0
## The draft's picked step (-1: none). New steps go in after it.
var picked_step: int = -1
## The kind a map click adds while editing.
var armed: OperationStep.Kind = OperationStep.Kind.MOVE
## A capture click also adds captures of the points on the way there (`OperationRoute`).
var route: bool = true
var hint: String = ""


func is_editing() -> bool:
	return draft != null


## Opens a draft: a copy of `operation`, or a new one for `team` when null.
func open(team: int, operation: Operation = null) -> void:
	_set_draft(OperationDraft.of(operation) if operation != null else OperationDraft.blank(team))
	picked_id = draft.id
	picked_step = draft.steps.size() - 1
	changed.emit()


func close() -> void:
	_set_draft(null)
	picked_step = -1
	changed.emit()


func pick(operation_id: int) -> void:
	if picked_id != operation_id:
		picked_id = operation_id
		changed.emit()


func pick_step(index: int) -> void:
	var clamped: int = clampi(index, -1, draft.steps.size() - 1) if draft != null else -1
	if picked_step != clamped:
		picked_step = clamped
		changed.emit()


func arm(kind: OperationStep.Kind) -> void:
	if armed != kind:
		armed = kind
		changed.emit()


func set_route(on: bool) -> void:
	if route != on:
		route = on
		changed.emit()


func say(text: String) -> void:
	if hint != text:
		hint = text
		hinted.emit(text)


## Where a new step goes: after the picked step, else at the end.
func insert_index() -> int:
	if draft == null:
		return 0
	return draft.steps.size() if picked_step < 0 else picked_step + 1


func _set_draft(new_draft: OperationDraft) -> void:
	if draft != null and draft.changed.is_connected(_on_draft_changed):
		draft.changed.disconnect(_on_draft_changed)
	draft = new_draft
	if draft != null:
		draft.changed.connect(_on_draft_changed)


func _on_draft_changed() -> void:
	if picked_step >= draft.steps.size():
		picked_step = draft.steps.size() - 1
	changed.emit()
