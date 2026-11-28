class_name PlanOperationBook
extends OperationBook
## The preparation phase's `PrepPlan` as the operations panel and map see it: nothing runs, and every squad is still at
## its mothership. Which squads are picked out is this book's, in place of a unit selection.

## The picked squads changed.
signal picks_changed

var plan: PrepPlan
var picks := PackedInt32Array()
## Where planned squads are drawn from.
var _home: Vector3


func _init(prep_plan: PrepPlan, home: Vector3) -> void:
	plan = prep_plan
	_home = home


func toggle_pick(squad_id: int) -> void:
	var at: int = picks.find(squad_id)
	if at >= 0:
		picks.remove_at(at)
	else:
		picks.append(squad_id)
	picks_changed.emit()


func is_ready() -> bool:
	return true


func runs() -> bool:
	return false


func operations_of(_team: int) -> Array[Operation]:
	return plan.operations.duplicate()


func get_operation(id: int) -> Operation:
	return plan.get_operation(id)


func squads_of(_team: int) -> Array[SquadRecord]:
	return plan.squads.duplicate()


func squad_line(squad: SquadRecord) -> String:
	return "%s · %d UNITS" % [squad.display_name.to_upper(), squad.roster.size()]


func squad_spot(squad_id: int) -> Vector3:
	return _home if plan.get_squad(squad_id) != null else Vector3.INF


func selected_squads(_selection: Selection, _team: int) -> PackedInt32Array:
	var out := PackedInt32Array()
	for id: int in picks:
		if plan.get_squad(id) != null:
			out.append(id)
	return out


func submit(order: Order) -> bool:
	match order.kind:
		Order.Kind.SAVE_OPERATION:
			var id: int = plan.save_operation(order.operation_id, order.operation_name, order.operation_steps,
					order.squad_ids)
			if id == 0:
				return false
			order.operation_id = id
			return true
		Order.Kind.END_OPERATION:
			return plan.end_operation(order.operation_id)
	return false


func state_text(operation: Operation) -> String:
	return "NO SQUADS" if operation.slots.is_empty() else "PLANNED"
