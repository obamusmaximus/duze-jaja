class_name PrepPlan
extends RefCounted
## The opening being composed in the preparation phase (`docs/mechanics/match.md`, "Preparation"): editable squads and
## operations, kept within the opening's budget and carryall limit, and turned into an `OpeningPlan` to play. Plain
## data: nothing here touches the match. A squad is a `SquadRecord` whose `roster` is what it is made of.

signal changed

var team: int = 0
var squads: Array[SquadRecord] = []
## As the planning views show them; none of them runs.
var operations: Array[Operation] = []

var _match_stats: MatchStats
var _economy_stats: EconomyStats
var _hold_volume: float = 0.0
var _next_squad_id: int = 1
var _next_operation_id: int = 1


func _init(of_team: int, match_stats: MatchStats, economy_stats: EconomyStats, hold_volume: float) -> void:
	team = of_team
	_match_stats = match_stats
	_economy_stats = economy_stats
	_hold_volume = hold_volume


func budget() -> int:
	return _match_stats.opening_budget


func carryall_limit() -> int:
	return _match_stats.opening_carryalls


func cost() -> int:
	var total: int = 0
	for squad: SquadRecord in squads:
		total += cost_of(squad.roster)
	return total


func carryalls() -> int:
	var total: int = 0
	for squad: SquadRecord in squads:
		total += carryalls_of(squad.roster)
	return total


static func cost_of(type_ids: PackedStringArray) -> int:
	var total: int = 0
	for type: UnitStats in types_of(type_ids):
		total += type.cost
	return total


## The carryalls a squad of these types takes; a squadron takes none.
func carryalls_of(type_ids: PackedStringArray) -> int:
	if type_ids.is_empty() or is_air(type_ids):
		return 0
	return OpeningPlan.loads(types_of(type_ids), _hold_volume).size()


static func types_of(type_ids: PackedStringArray) -> Array[UnitStats]:
	var out: Array[UnitStats] = []
	for id: String in type_ids:
		var type: UnitStats = UnitCatalog.by_id(StringName(id))
		if type != null:
			out.append(type)
	return out


## Whether these types make a squadron.
static func is_air(type_ids: PackedStringArray) -> bool:
	var types: Array[UnitStats] = types_of(type_ids)
	return not types.is_empty() and types.all(func(type: UnitStats) -> bool: return type.flying)


func get_squad(id: int) -> SquadRecord:
	for squad: SquadRecord in squads:
		if squad.id == id:
			return squad
	return null


## Why a new squad of these types can't be added, or "".
func refusal_to_add(type_ids: PackedStringArray) -> String:
	return _refusal(type_ids, cost_of(type_ids), carryalls_of(type_ids))


## Why squad `id` can't take one more of `type_id`, or "".
func refusal_to_grow(id: int, type_id: StringName) -> String:
	var squad: SquadRecord = get_squad(id)
	if squad == null:
		return "NO SUCH SQUAD"
	var grown: PackedStringArray = squad.roster.duplicate()
	grown.append(String(type_id))
	var type: UnitStats = UnitCatalog.by_id(type_id)
	if type == null:
		return "UNKNOWN UNIT"
	return _refusal(grown, type.cost, carryalls_of(grown) - carryalls_of(squad.roster))


## `added_cost` and `added_carryalls` are what the change would add to the plan.
func _refusal(type_ids: PackedStringArray, added_cost: int, added_carryalls: int) -> String:
	var types: Array[UnitStats] = types_of(type_ids)
	var aircraft: int = types.filter(func(type: UnitStats) -> bool: return type.flying).size()
	if aircraft > 0 and aircraft < types.size():
		return "AIRCRAFT CAN'T JOIN GROUND UNITS"
	if aircraft > _economy_stats.squadron_max:
		return "SQUADRON IS FULL"
	if aircraft == 0 and not types.is_empty() and OpeningPlan.loads(types, _hold_volume).is_empty():
		return "CAN'T BE CARRIED"
	if added_cost > 0 and cost() + added_cost > budget():
		return "OVER BUDGET"
	if added_carryalls > 0 and carryalls() + added_carryalls > carryall_limit():
		return "NO CARRYALL LEFT"
	return ""


## A new squad (empty, or made of `type_ids`), or null if the limits refuse it.
func add_squad(squad_name: String, job: SquadSpec.Job, type_ids := PackedStringArray(),
		supplied: bool = true) -> SquadRecord:
	if refusal_to_add(type_ids) != "":
		return null
	var squad: SquadRecord = _append_squad(squad_name, job, type_ids, supplied)
	changed.emit()
	return squad


func remove_squad(id: int) -> void:
	var squad: SquadRecord = get_squad(id)
	if squad == null:
		return
	squads.erase(squad)
	for operation: Operation in operations:
		operation.slots.erase(id)
	changed.emit()


func add_unit(id: int, type_id: StringName) -> bool:
	if refusal_to_grow(id, type_id) != "":
		return false
	var squad: SquadRecord = get_squad(id)
	squad.roster.append(String(type_id))
	squad.squadron = is_air(squad.roster)
	changed.emit()
	return true


func remove_unit(id: int, type_id: StringName) -> void:
	var squad: SquadRecord = get_squad(id)
	if squad == null:
		return
	var at: int = squad.roster.rfind(String(type_id))
	if at < 0:
		return
	squad.roster.remove_at(at)
	squad.squadron = is_air(squad.roster)
	changed.emit()


func rename_squad(id: int, squad_name: String) -> void:
	var squad: SquadRecord = get_squad(id)
	if squad != null and squad.display_name != squad_name:
		squad.display_name = squad_name
		changed.emit()


func set_job(id: int, job: SquadSpec.Job) -> void:
	var squad: SquadRecord = get_squad(id)
	if squad != null and squad.job != job:
		squad.job = job
		changed.emit()


func set_supplied(id: int, supplied: bool) -> void:
	var squad: SquadRecord = get_squad(id)
	if squad != null and squad.supplied != supplied:
		squad.supplied = supplied
		changed.emit()


func get_operation(id: int) -> Operation:
	for operation: Operation in operations:
		if operation.id == id:
			return operation
	return null


## The operation a squad is assigned to, or null.
func operation_of(squad_id: int) -> Operation:
	for operation: Operation in operations:
		if operation.slots.has(squad_id):
			return operation
	return null


## As `Operations.save`: makes (`id` 0) or replaces an operation; a squad is in one at a time. Returns its id, or 0.
func save_operation(id: int, operation_name: String, steps: Array[OperationStep], squad_ids: PackedInt32Array) -> int:
	var operation: Operation = get_operation(id)
	if steps.is_empty() or (id != 0 and operation == null):
		return 0
	if operation == null:
		operation = Operation.new()
		operation.id = _next_operation_id
		_next_operation_id += 1
		operation.team = team
		operations.append(operation)
	operation.name = operation_name if operation_name != "" else "OPERATION %d" % operation.id
	operation.steps.assign(steps.map(func(each: OperationStep) -> OperationStep: return each.copy()))
	operation.slots = {}
	for squad_id: int in squad_ids:
		if get_squad(squad_id) == null:
			continue
		var other: Operation = operation_of(squad_id)
		if other != null:
			other.slots.erase(squad_id)
		operation.slots[squad_id] = Operation.Slot.new()
	changed.emit()
	return operation.id


func end_operation(id: int) -> bool:
	var operation: Operation = get_operation(id)
	if operation == null:
		return false
	operations.erase(operation)
	changed.emit()
	return true


## The plan to play. Empty squads are left out.
func to_opening(plan_name: String = "PREPARED") -> OpeningPlan:
	var plan := OpeningPlan.new()
	plan.name = plan_name
	var index_of: Dictionary = {}
	for squad: SquadRecord in squads:
		if not squad.roster.is_empty():
			index_of[squad.id] = plan.add_group(squad.display_name, squad.job, types_of(squad.roster), squad.supplied)
	for operation: Operation in operations:
		var indices := PackedInt32Array()
		for squad_id: int in operation.slots:
			if index_of.has(squad_id):
				indices.append(index_of[squad_id])
		var steps: Array[OperationStep] = []
		for step: OperationStep in operation.steps:
			steps.append(step.copy())
		plan.add_task(operation.name, indices, steps)
	return plan


## Replaces everything with `plan`'s squads and operations, even past today's limits (`problem` then says so).
func load_opening(plan: OpeningPlan) -> void:
	squads.clear()
	operations.clear()
	var ids := PackedInt32Array()
	for group: OpeningPlan.Group in plan.groups:
		ids.append(_append_squad(group.spec.display_name, group.spec.job, group.spec.type_ids, group.supplied).id)
	for task: OpeningPlan.Task in plan.tasks:
		var squad_ids := PackedInt32Array()
		for index: int in task.groups:
			if index >= 0 and index < ids.size():
				squad_ids.append(ids[index])
		save_operation(0, task.name, task.steps, squad_ids)
	changed.emit()


## Why the plan can't be played as it stands, or "".
func problem() -> String:
	return to_opening().validate(_match_stats, _economy_stats, _hold_volume).to_upper()


## Drops squads, last first, until the plan can be played (for a timer that runs out over the limits).
func trim_to_limits() -> void:
	while not squads.is_empty() and problem() != "":
		remove_squad(squads.back().id)


func _append_squad(squad_name: String, job: SquadSpec.Job, type_ids: PackedStringArray,
		supplied: bool) -> SquadRecord:
	var squad := SquadRecord.new()
	squad.id = _next_squad_id
	_next_squad_id += 1
	squad.team = team
	squad.display_name = squad_name
	squad.job = job
	squad.supplied = supplied
	squad.roster = type_ids.duplicate()
	squad.squadron = is_air(type_ids)
	squad.aboard = false
	squads.append(squad)
	return squad
