class_name OpeningPlan
extends RefCounted
## What a team starts a match with, as plain data (`docs/mechanics/match.md`): its squads and squadrons, and the
## operations they carry out. Sent with `Order.opening`; `MatchTrial` builds it. Hand-written plans, the preparation
## screens and the AI commander all make one of these.


## One squad or squadron.
class Group extends RefCounted:
	var spec: SquadSpec
	## Guard supply replaces its losses while it guards a held point.
	var supplied: bool = true

	func to_dict() -> Dictionary:
		var data: Dictionary = spec.to_dict()
		data["supplied"] = supplied
		return data


## One operation: its steps, and the groups (indices into `groups`) assigned to it.
class Task extends RefCounted:
	var name: String = ""
	var steps: Array[OperationStep] = []
	var groups := PackedInt32Array()


var name: String = ""
var groups: Array[Group] = []
var tasks: Array[Task] = []


## Adds a squad (ground types) or squadron (aircraft) and returns its index, for `add_task`.
func add_group(group_name: String, job: SquadSpec.Job, types: Array[UnitStats], supplied: bool = true) -> int:
	var group := Group.new()
	group.spec = SquadSpec.from_types(group_name, job, types)
	group.supplied = supplied
	groups.append(group)
	return groups.size() - 1


func add_task(task_name: String, group_indices: PackedInt32Array, steps: Array[OperationStep]) -> void:
	var task := Task.new()
	task.name = task_name
	task.groups = group_indices
	task.steps.assign(steps)
	tasks.append(task)


func cost() -> int:
	var total: int = 0
	for group: Group in groups:
		total += group.spec.cost()
	return total


## The carryalls it takes: each squad as many as hold all of it, shared with no other squad; squadrons none.
func carryalls(hold_volume: float) -> int:
	var total: int = 0
	for group: Group in groups:
		if not group.spec.is_squadron():
			total += loads(group.spec.types(), hold_volume).size()
	return total


## `types` split into holds of `hold_volume`: the biggest first, each into the first hold with room. Empty if one
## can't be carried at all.
static func loads(types: Array[UnitStats], hold_volume: float) -> Array[Array]:
	var sorted: Array[UnitStats] = types.duplicate()
	# Equal sizes keep the plan's order, so the same plan always loads the same way.
	var order: Array = range(sorted.size())
	order.sort_custom(func(a: int, b: int) -> bool:
		var first: float = Cargo.size_of(types[a])
		var second: float = Cargo.size_of(types[b])
		return first > second if first != second else a < b)
	var out: Array[Array] = []
	var rooms: Array[float] = []
	for index: int in order:
		var size: float = Cargo.size_of(types[index])
		if size <= 0.0 or size > hold_volume + Cargo.EPSILON:
			return []
		var into: int = 0
		while into < rooms.size() and size > rooms[into] + Cargo.EPSILON:
			into += 1
		if into == rooms.size():
			rooms.append(hold_volume)
			out.append([])
		rooms[into] -= size
		out[into].append(types[index])
	return out


## "" if it may be played, else why not. A squad may be any size; a squadron keeps to `squadron_max`.
func validate(match_stats: MatchStats, economy_stats: EconomyStats, hold_volume: float) -> String:
	for group: Group in groups:
		var spec: SquadSpec = group.spec
		if spec == null or spec.type_ids.is_empty():
			return "an empty squad"
		if spec.types().size() != spec.type_ids.size():
			return "%s: unknown unit type" % spec.display_name
		if spec.is_squadron():
			if spec.type_ids.size() > economy_stats.squadron_max:
				return "%s: too many aircraft" % spec.display_name
		elif spec.types().any(func(type: UnitStats) -> bool: return type.flying):
			return "%s: aircraft can't join ground units" % spec.display_name
		elif loads(spec.types(), hold_volume).is_empty():
			return "%s: a unit that can't be carried" % spec.display_name
	var assigned: Dictionary = {}
	for task: Task in tasks:
		if task.steps.is_empty():
			return "%s: no steps" % task.name
		for index: int in task.groups:
			if index < 0 or index >= groups.size():
				return "%s: no such squad" % task.name
			if assigned.has(index):
				return "%s: a squad is in one operation at a time" % task.name
			assigned[index] = true
	if cost() > match_stats.opening_budget:
		return "over budget: %d of %d" % [cost(), match_stats.opening_budget]
	if carryalls(hold_volume) > match_stats.opening_carryalls:
		return "too many carryalls: %d of %d" % [carryalls(hold_volume), match_stats.opening_carryalls]
	return ""


func to_dict() -> Dictionary:
	return {
		"name": name,
		"groups": groups.map(func(group: Group) -> Dictionary: return group.to_dict()),
		"operations": tasks.map(func(task: Task) -> Dictionary: return {
			"name": task.name, "groups": Array(task.groups),
			"steps": task.steps.map(func(step: OperationStep) -> Dictionary: return step.to_dict())}),
	}


## A group as `Group.to_dict` wrote it, or null if it doesn't read.
static func group_from_dict(data: Dictionary) -> Group:
	var job: String = str(data.get("job", ""))
	var types: Variant = data.get("types")
	if not SquadSpec.Job.has(job) or not types is Array:
		return null
	var group := Group.new()
	group.spec = SquadSpec.new()
	group.spec.display_name = str(data.get("name", "Squad"))
	group.spec.job = SquadSpec.Job[job] as SquadSpec.Job
	for id: Variant in types:
		if UnitCatalog.by_id(StringName(str(id))) != null:
			group.spec.type_ids.append(str(id))
	group.supplied = data.get("supplied", true) == true
	return group


## A plan as `to_dict` wrote it, or null if it doesn't read.
static func from_dict(data: Dictionary) -> OpeningPlan:
	var group_rows: Variant = data.get("groups")
	var task_rows: Variant = data.get("operations")
	if not group_rows is Array or not task_rows is Array:
		return null
	var plan := OpeningPlan.new()
	plan.name = str(data.get("name", ""))
	for row: Variant in group_rows:
		var group: Group = group_from_dict(row) if row is Dictionary else null
		if group == null:
			return null # The operations count on every group's place.
		plan.groups.append(group)
	for row: Variant in task_rows:
		if not row is Dictionary or not row.get("steps") is Array or not row.get("groups") is Array:
			return null
		var steps: Array[OperationStep] = []
		for step: Variant in row["steps"]:
			if not step is Dictionary or not step.get("position") is Vector3 \
					or not OperationStep.Kind.has(str(step.get("kind")).to_upper()):
				return null
			steps.append(OperationStep.from_dict(step))
		plan.add_task(str(row.get("name", "")), PackedInt32Array(row["groups"]), steps)
	return plan
