class_name AiArmy
extends RefCounted
## The AI commander's army layer (`docs/mechanics/ai.md`): turns the strategy's scores into goals, each carried out by
## one operation the AI owns, and picks the squads for them. Hold: [capture, guard] on a threatened point until it has
## `hold_ratio` x the threat. Push, one at a time: [guard the staging spot, capture, guard the target]; the go comes
## once enough strength has gathered, the push is called off after `gather_timeout` and pulls back under
## `retreat_ratio`. Squads are taken free ones first, then interior garrisons, then frontier garrisons beyond
## `garrison_keep` (and for a hold, a gathering push's). Orders only through the issuer. Simulation.

## Squad sources, best first.
enum Tier { FREE, INTERIOR, FRONTIER, GATHERING, NONE }

var goals: Array[AiGoal] = []
## Point index to the match time before which it isn't pushed again.
var cooldowns: Dictionary = {}

var _next_id: int = 1
## Operation ids the AI made, so it can end those left without squads.
var _owned: Dictionary = {}


## Operation id to goal id, for the active goals.
func goal_ops() -> Dictionary:
	var out: Dictionary = {}
	for goal: AiGoal in goals:
		if goal.is_active() and goal.operation_id != 0:
			out[goal.operation_id] = goal.id
	return out


func push_goal() -> AiGoal:
	for goal: AiGoal in goals:
		if goal.kind == AiGoal.Kind.PUSH and goal.is_active():
			return goal
	return null


func update(picture: AiPicture, world: AiWorld, stats: AiStats, journal: AiJournal) -> void:
	for goal: AiGoal in goals:
		_follow(goal, picture, world, stats)
	_holds(picture, world, stats, journal)
	_push(picture, world, stats, journal)
	_clean_up(world)
	goals = goals.filter(func(goal: AiGoal) -> bool: return goal.is_active())


## Keeps a goal's squads to those still in its operation; a goal whose operation or squads are gone fails.
func _follow(goal: AiGoal, picture: AiPicture, world: AiWorld, stats: AiStats) -> void:
	if not goal.is_active():
		return
	var operation: Operation = world.operations.get_operation(goal.operation_id)
	var kept := PackedInt32Array()
	if operation != null:
		for id: int in goal.squad_ids:
			if operation.slots.has(id) and picture.squads.has(id):
				kept.append(id)
	goal.squad_ids = kept
	if operation == null or kept.is_empty():
		_set_state(goal, AiGoal.State.FAILED, picture)
		if goal.kind == AiGoal.Kind.PUSH:
			cooldowns[goal.point] = picture.time + stats.retarget_cooldown


func _holds(picture: AiPicture, world: AiWorld, stats: AiStats, journal: AiJournal) -> void:
	for goal: AiGoal in goals:
		if goal.kind == AiGoal.Kind.HOLD and goal.is_active():
			_keep_hold(goal, picture, stats, journal)
	var order: Array[AiPicture.PointInfo] = picture.points.filter(
			func(info: AiPicture.PointInfo) -> bool: return info.hold_score > 0.0)
	order.sort_custom(func(a: AiPicture.PointInfo, b: AiPicture.PointInfo) -> bool: return a.hold_score > b.hold_score)
	for info: AiPicture.PointInfo in order:
		var goal: AiGoal = _goal_at(AiGoal.Kind.HOLD, info.index)
		var fresh: bool = goal == null
		if fresh:
			goal = _make(AiGoal.Kind.HOLD, info, picture)
			goal.state = AiGoal.State.HOLDING
			goal.staging = info.position
		goal.score = info.hold_score
		goal.reason = info.hold_reason
		goal.need = info.threat * stats.hold_ratio
		goal.have = info.own_strength + _on_the_way(goal, picture, stats)
		var added: Array[AiPicture.SquadInfo] = []
		if goal.have < goal.need:
			added = _take(picture, world, stats, info.position, goal.need - goal.have, info.index, true, false)
		if added.is_empty():
			if fresh:
				continue # Nothing to send: try again next think.
		else:
			for squad: AiPicture.SquadInfo in added:
				goal.squad_ids.append(squad.id)
				goal.have += squad.strength
		if fresh:
			goals.append(goal)
		if not added.is_empty():
			_save(goal, world, [_step(OperationStep.Kind.CAPTURE, info.position), _step(OperationStep.Kind.GUARD, info.position)])
			journal.add(picture.time, "hold", "HOLD %s: %d squad%s sent (%s; need %d, have %d)" % [info.name,
					added.size(), "" if added.size() == 1 else "s", info.hold_reason, roundi(goal.need), roundi(goal.have)],
					added[0].position, info.position)


## A hold ends once its point has been out of danger `hold_calm_time` (its squads stay, guarding), or is lost.
func _keep_hold(goal: AiGoal, picture: AiPicture, stats: AiStats, journal: AiJournal) -> void:
	var info: AiPicture.PointInfo = picture.points[goal.point]
	if not info.ours:
		_set_state(goal, AiGoal.State.DONE, picture)
		journal.add(picture.time, "hold", "HOLD %s over: the point is lost" % info.name)
		return
	if info.hold_score > 0.0:
		goal.calm_since = -1.0
		return
	goal.score = 0.0
	goal.reason = info.hold_reason
	if goal.calm_since < 0.0:
		goal.calm_since = picture.time
	elif picture.time - goal.calm_since >= stats.hold_calm_time:
		_set_state(goal, AiGoal.State.DONE, picture)
		journal.add(picture.time, "hold", "HOLD %s over: calm for %ds, squads stay on guard" % [info.name,
				roundi(stats.hold_calm_time)])


func _push(picture: AiPicture, world: AiWorld, stats: AiStats, journal: AiJournal) -> void:
	var goal: AiGoal = push_goal()
	if goal == null:
		_start_push(picture, world, stats, journal)
		return
	var target: AiPicture.PointInfo = picture.points[goal.point]
	goal.score = target.push_score
	if target.ours:
		_set_state(goal, AiGoal.State.DONE, picture)
		journal.add(picture.time, "push", "PUSH %s done: the point is ours" % target.name)
		return
	match goal.state:
		AiGoal.State.GATHER:
			_gather(goal, target, picture, world, stats, journal)
		AiGoal.State.ATTACK:
			_attack(goal, target, picture, world, stats, journal)


func _start_push(picture: AiPicture, world: AiWorld, stats: AiStats, journal: AiJournal) -> void:
	var index: int = AiStrategy.best_push(picture)
	if index < 0:
		return
	var target: AiPicture.PointInfo = picture.points[index]
	var goal: AiGoal = _make(AiGoal.Kind.PUSH, target, picture)
	goal.score = target.push_score
	goal.reason = target.push_reason
	goal.need = maxf(stats.min_push_strength, target.defence * stats.push_ratio)
	goal.from_point = AiStrategy.from_point(picture, world, index) if target.linked else -1
	var drop: bool = goal.from_point < 0
	goal.staging = target.position if drop else _staging(picture.points[goal.from_point].position, target.position, world, stats)
	var squads: Array[AiPicture.SquadInfo] = _take(picture, world, stats, goal.staging, goal.need, -1, false, drop)
	if not squads.any(func(squad: AiPicture.SquadInfo) -> bool: return not squad.squadron):
		return # Aircraft alone can't take a point: wait for a ground squad.
	for squad: AiPicture.SquadInfo in squads:
		goal.squad_ids.append(squad.id)
		goal.have += squad.strength
	goals.append(goal)
	if drop:
		goal.state = AiGoal.State.ATTACK
		_save(goal, world, _attack_steps(target))
		journal.add(picture.time, "push", "PUSH %s by carryall drop: %d squads (%s)" % [target.name, squads.size(),
				target.push_reason], world.home, target.position)
		return
	goal.state = AiGoal.State.GATHER
	var steps: Array[OperationStep] = [_step(OperationStep.Kind.GUARD, goal.staging)]
	steps.append_array(_attack_steps(target))
	_save(goal, world, steps)
	journal.add(picture.time, "push", "PUSH %s: gather %d squads short of it (%s; need %d)" % [target.name,
			squads.size(), target.push_reason, roundi(goal.need)], squads[0].position, goal.staging)


## Waits for strength at the staging spot, adding squads while short; goes when there is enough, else calls it off.
func _gather(goal: AiGoal, target: AiPicture.PointInfo, picture: AiPicture, world: AiWorld, stats: AiStats,
		journal: AiJournal) -> void:
	goal.need = maxf(stats.min_push_strength, target.defence * stats.push_ratio)
	var total: float = 0.0
	goal.have = 0.0
	for id: int in goal.squad_ids:
		var squad: AiPicture.SquadInfo = picture.squads[id]
		total += squad.strength
		if not squad.aboard and AiWorld.flat_distance(squad.position, goal.staging) <= stats.gather_radius:
			goal.have += squad.strength
	goal.reason = "gathering %d of %d at the staging spot (%s)" % [roundi(goal.have), roundi(goal.need), target.push_reason]
	if total < goal.need:
		var added: Array[AiPicture.SquadInfo] = _take(picture, world, stats, goal.staging, goal.need - total, -1, false, false)
		if not added.is_empty():
			for squad: AiPicture.SquadInfo in added:
				goal.squad_ids.append(squad.id)
			_save(goal, world, _steps_of(goal, world))
			journal.add(picture.time, "push", "PUSH %s: %d more squad%s to gather (%d of %d)" % [target.name,
					added.size(), "" if added.size() == 1 else "s", roundi(total), roundi(goal.need)],
					added[0].position, goal.staging)
	var operation: Operation = world.operations.get_operation(goal.operation_id)
	if goal.have >= goal.need and operation.step == 0:
		if world.issuer.issue(Order.go_operation(world.team, goal.operation_id)):
			_set_state(goal, AiGoal.State.ATTACK, picture)
			journal.add(picture.time, "go", "GO on %s: %d gathered against defence ~%d" % [target.name,
					roundi(goal.have), roundi(target.defence)], goal.staging, target.position)
		return
	if picture.time - goal.state_since > stats.gather_timeout:
		world.issuer.issue(Order.end_operation(world.team, goal.operation_id))
		_set_state(goal, AiGoal.State.FAILED, picture)
		cooldowns[goal.point] = picture.time + stats.retarget_cooldown
		journal.add(picture.time, "call_off", "PUSH %s called off: only %d of %d gathered in %ds" % [target.name,
				roundi(goal.have), roundi(goal.need), roundi(stats.gather_timeout)])


## Follows the attack: done when the point is taken, pulls back to the own point it came from when too weak (a carryall
## drop has none: its operation ends and the squads stay).
func _attack(goal: AiGoal, target: AiPicture.PointInfo, picture: AiPicture, world: AiWorld, stats: AiStats,
		journal: AiJournal) -> void:
	goal.have = 0.0
	for id: int in goal.squad_ids:
		goal.have += (picture.squads[id] as AiPicture.SquadInfo).strength
	goal.need = target.defence * stats.retreat_ratio
	goal.reason = "attacking: %d against defence ~%d (pulls back under %d)" % [roundi(goal.have),
			roundi(target.defence), roundi(goal.need)]
	var operation: Operation = world.operations.get_operation(goal.operation_id)
	var guarding: bool = operation.current() != null and operation.current().kind == OperationStep.Kind.GUARD \
			and operation.current().position.is_equal_approx(target.position)
	var ground: bool = false
	for id: int in goal.squad_ids:
		ground = ground or not (picture.squads[id] as AiPicture.SquadInfo).squadron
	if guarding and ground and goal.have >= goal.need:
		# Past its capture step but the point isn't ours: taken back from it at once. Capture it again.
		_save(goal, world, _attack_steps(target))
		journal.add(picture.time, "push", "PUSH %s: lost it again at once, capturing again" % target.name)
		return
	if goal.have >= goal.need and ground:
		return
	if not ground:
		goal.reason = "no ground squad left to capture with"
	# A carryall drop has no way back over land: it stays and fights on.
	var back: int = goal.from_point
	_set_state(goal, AiGoal.State.FAILED, picture)
	cooldowns[goal.point] = picture.time + stats.retarget_cooldown
	if back < 0:
		world.issuer.issue(Order.end_operation(world.team, goal.operation_id))
		journal.add(picture.time, "retreat", "PUSH %s failed: %d left, no way back over land" % [target.name,
				roundi(goal.have)])
		return
	var to: Vector3 = picture.points[back].position
	world.issuer.issue(Order.save_operation(world.team, goal.operation_id, "AI FALL BACK %s" % picture.points[back].name,
			[_step(OperationStep.Kind.MOVE, to), _step(OperationStep.Kind.GUARD, to)], goal.squad_ids))
	journal.add(picture.time, "retreat", "PULL BACK from %s to %s: %d left against ~%d%s" % [target.name,
			picture.points[back].name, roundi(goal.have), roundi(target.defence), "" if ground else ", no ground squad"],
			target.position, to)


## Squads for a goal near `at`, best source first and nearest within it, until their strength reaches `wanted`.
## `skip_point`'s garrison is left out; `for_hold` may take from a gathering push; `drop_only` takes only squads
## waiting aboard.
func _take(picture: AiPicture, world: AiWorld, stats: AiStats, at: Vector3, wanted: float, skip_point: int,
		for_hold: bool, drop_only: bool) -> Array[AiPicture.SquadInfo]:
	var spare: Dictionary = _spare_garrisons(picture, stats)
	var choices: Array[Array] = [] # [tier, distance, squad]
	for squad: AiPicture.SquadInfo in picture.squads.values():
		if squad.strength <= 0.0 or (drop_only and (not squad.aboard or squad.squadron)):
			continue
		var record: SquadRecord = world.squads.get_squad(squad.id)
		if record == null or record.building:
			continue
		var tier: Tier = _tier(squad, picture, spare, skip_point, for_hold)
		if tier != Tier.NONE:
			choices.append([tier, AiWorld.flat_distance(squad.position, at), squad])
	choices.sort_custom(func(a: Array, b: Array) -> bool: return a[0] < b[0] or (a[0] == b[0] and a[1] < b[1]))
	var out: Array[AiPicture.SquadInfo] = []
	var sum: float = 0.0
	for choice: Array in choices:
		if sum >= wanted:
			break
		var squad: AiPicture.SquadInfo = choice[2]
		out.append(squad)
		sum += squad.strength
		# Taken: no other goal this think may take it.
		squad.role = AiPicture.Role.COMMITTED
	return out


func _tier(squad: AiPicture.SquadInfo, picture: AiPicture, spare: Dictionary, skip_point: int, for_hold: bool) -> Tier:
	match squad.role:
		AiPicture.Role.FREE:
			return Tier.FREE
		AiPicture.Role.GARRISON:
			if squad.point == skip_point:
				return Tier.NONE
			var info: AiPicture.PointInfo = picture.points[squad.point]
			if info.hold_score > 0.0:
				return Tier.NONE
			if squad.squadron:
				return Tier.INTERIOR
			if not spare.has(squad.id):
				return Tier.NONE
			return Tier.INTERIOR if info.linked and not info.frontier else Tier.FRONTIER
		AiPicture.Role.COMMITTED:
			var goal: AiGoal = _goal(squad.goal_id)
			if for_hold and goal != null and goal.kind == AiGoal.Kind.PUSH and goal.state == AiGoal.State.GATHER:
				return Tier.GATHERING
	return Tier.NONE


## Ground garrison squads beyond the strongest few of each point: `garrison_keep` on frontier (and unlinked) points,
## `interior_keep` on interior ones, and enough squads with flak that `antiair_keep` of those kept have it.
func _spare_garrisons(picture: AiPicture, stats: AiStats) -> Dictionary:
	var out: Dictionary = {}
	for info: AiPicture.PointInfo in picture.points:
		var ground: Array[AiPicture.SquadInfo] = []
		for id: int in info.garrison:
			var squad: AiPicture.SquadInfo = picture.squads[id]
			if not squad.squadron:
				ground.append(squad)
		ground.sort_custom(func(a: AiPicture.SquadInfo, b: AiPicture.SquadInfo) -> bool: return a.strength > b.strength)
		var keep: int = stats.interior_keep if info.linked and not info.frontier else stats.garrison_keep
		# The strongest `keep` stay, and so do squads with flak until `antiair_keep` of those kept have it.
		var air_left: int = stats.antiair_keep
		for i: int in ground.size():
			var has_air: bool = ground[i].anti_air > 0.0
			if i < keep or (has_air and air_left > 0):
				if has_air:
					air_left -= 1
				continue
			out[ground[i].id] = true
	return out


## Strength of a hold's squads still on their way (beyond `own_radius` of the point).
func _on_the_way(goal: AiGoal, picture: AiPicture, stats: AiStats) -> float:
	var sum: float = 0.0
	for id: int in goal.squad_ids:
		var squad: AiPicture.SquadInfo = picture.squads[id]
		if squad.aboard or AiWorld.flat_distance(squad.position, goal.staging) > stats.own_radius:
			sum += squad.strength
	return sum


## Where a push from `from` on `to` gathers: `stage_distance` short of the target (at most half way back), on walkable
## ground of the target's land mass if there is any along the way.
func _staging(from: Vector3, to: Vector3, world: AiWorld, stats: AiStats) -> Vector3:
	var flat := Vector3(to.x - from.x, 0.0, to.z - from.z)
	var length: float = flat.length()
	var back: float = minf(stats.stage_distance, length * 0.5)
	var map: MapGrid = world.registry.map
	var spot: Vector3 = to - flat / maxf(length, 0.001) * back
	if map == null or not map.is_built():
		return spot
	var want: int = map.region_at_point(to, 24)
	# From the wanted spot toward the target, the first that stands on the target's land.
	for i: int in 11:
		var at: Vector3 = spot.lerp(to, float(i) / 10.0)
		var region: int = map.region_at_point(at, 4)
		if region != 0 and (want == 0 or region == want):
			var cell: Vector2i = map.nearest_walkable(map.cell_of(at))
			var ground: Vector3 = map.cell_center(cell)
			return Vector3(ground.x, map.ground_height(ground), ground.z)
	return spot


func _attack_steps(target: AiPicture.PointInfo) -> Array[OperationStep]:
	return [_step(OperationStep.Kind.CAPTURE, target.position), _step(OperationStep.Kind.GUARD, target.position)]


## The steps a goal's operation already has (re-saved unchanged when squads are added, so progress is kept).
func _steps_of(goal: AiGoal, world: AiWorld) -> Array[OperationStep]:
	var operation: Operation = world.operations.get_operation(goal.operation_id)
	var out: Array[OperationStep] = []
	if operation != null:
		out.assign(operation.steps)
	return out


func _save(goal: AiGoal, world: AiWorld, steps: Array[OperationStep]) -> void:
	var order := Order.save_operation(world.team, goal.operation_id, "AI %s %s" % [goal.kind_name(), goal.point_name],
			steps, goal.squad_ids)
	if world.issuer.issue(order):
		goal.operation_id = order.operation_id
		_owned[order.operation_id] = true


## Ends the AI's own operations that have no squads left.
func _clean_up(world: AiWorld) -> void:
	for id: int in _owned.keys():
		var operation: Operation = world.operations.get_operation(id)
		if operation == null:
			_owned.erase(id)
		elif operation.slots.is_empty():
			world.issuer.issue(Order.end_operation(world.team, id))
			_owned.erase(id)


func _make(kind: AiGoal.Kind, info: AiPicture.PointInfo, picture: AiPicture) -> AiGoal:
	var goal := AiGoal.new()
	goal.id = _next_id
	_next_id += 1
	goal.kind = kind
	goal.point = info.index
	goal.point_name = info.name
	goal.started = picture.time
	goal.state_since = picture.time
	return goal


func _set_state(goal: AiGoal, state: AiGoal.State, picture: AiPicture) -> void:
	goal.state = state
	goal.state_since = picture.time


func _goal(id: int) -> AiGoal:
	for goal: AiGoal in goals:
		if goal.id == id:
			return goal
	return null


func _goal_at(kind: AiGoal.Kind, point: int) -> AiGoal:
	for goal: AiGoal in goals:
		if goal.kind == kind and goal.point == point and goal.is_active():
			return goal
	return null


static func _step(kind: OperationStep.Kind, at: Vector3) -> OperationStep:
	return OperationStep.make(kind, at)
