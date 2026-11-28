class_name GuardSupply
extends Node
## The supply line of a held point (`docs/mechanics/match.md`, "Guard supply"): while a squad's operation stands at a
## guard step on a point its team holds, its losses are built again on a production line (paid at the usual price,
## automatically) and a carryall flies them to the point, where they join it. One run per squad at a time, no sooner
## than `supply_interval` after the last. Pausing the operation for the squad, or `SquadRecord.supplied`, switches it
## off. Simulation: add it to the tree, then call `setup`. A playtest probe (event `supply`).

signal playtest_event(event: StringName, data: Dictionary)


## One squad's run, from queued to flying.
class Run extends RefCounted:
	var job: ProductionLine.Job
	## The guard spot it was ordered for.
	var spot := Vector3.ZERO


var stats: MatchStats

var _registry: UnitRegistry
var _squads: SquadRegistry
var _operations: Operations
var _captures: CapturePoints
var _production: Production
var _issuer: CommandIssuer
## Squad id to its `Run` while the job is on a line.
var _runs: Dictionary = {}
## Squad id to the physics frame its last run was ordered.
var _ordered_at: Dictionary = {}
var _wait: float = 0.0


func setup(registry: UnitRegistry, squads: SquadRegistry, operations: Operations, captures: CapturePoints,
		production: Production, issuer: CommandIssuer, match_stats: MatchStats) -> void:
	_registry = registry
	_squads = squads
	_operations = operations
	_captures = captures
	_production = production
	_issuer = issuer
	stats = match_stats
	add_to_group(&"playtest_probe")
	process_physics_priority = -75 # After the operation runner.


func _physics_process(delta: float) -> void:
	if _production == null:
		return
	_dispatch()
	_wait -= delta
	if _wait > 0.0:
		return
	_wait = stats.supply_check_interval
	if stats.supply_enabled:
		for squad_id: int in _squads_in_operations():
			_consider(squad_id)


## What `squad` lacks of its full strength, counting its members on the map and everyone riding in any hold.
func losses(squad: SquadRecord) -> PackedStringArray:
	var missing: Array = Array(squad.roster)
	for unit: Unit in _registry.all_units():
		if not unit.alive or unit.team != squad.team:
			continue
		if unit.squad_id == squad.id:
			missing.erase(String(UnitCatalog.id_of(unit.stats)))
		if unit.cargo != null:
			for entry: CargoEntry in unit.cargo.entries:
				if entry.squad_id == squad.id:
					missing.erase(String(UnitCatalog.id_of(entry.unit_type)))
	return PackedStringArray(missing)


## The guard spot of the held point `squad_id` is guarding now, or `Vector3.INF`.
func guard_spot(squad_id: int) -> Vector3:
	var operation: Operation = _operations.operation_of(squad_id)
	if operation == null or operation.slot(squad_id).paused:
		return Vector3.INF
	var now: OperationStep = operation.current()
	if now == null or now.kind != OperationStep.Kind.GUARD:
		return Vector3.INF
	var point: CapturePoint = _captures.point_at(now.position)
	return now.position if point != null and point.owner == operation.team else Vector3.INF


func _squads_in_operations() -> PackedInt32Array:
	var out := PackedInt32Array()
	for team: int in _production.teams():
		for operation: Operation in _operations.of_team(team):
			out.append_array(operation.squad_ids())
	return out


## Orders a run for `squad_id` if it is guarding, short of units, has none on the way and its turn has come.
func _consider(squad_id: int) -> void:
	var squad: SquadRecord = _squads.get_squad(squad_id)
	if squad == null or squad.squadron or not squad.supplied or squad.supply > 0 or _runs.has(squad_id):
		return
	var spot: Vector3 = guard_spot(squad_id)
	if not spot.is_finite():
		return
	if _ordered_at.has(squad_id) and float(Engine.get_physics_frames() - int(_ordered_at[squad_id])) \
			/ Engine.physics_ticks_per_second < stats.supply_interval:
		return
	var spec: SquadSpec = _supply_spec(squad)
	if spec.type_ids.is_empty():
		return
	var job: ProductionLine.Job = _production.reinforce(squad, spec)
	if job == null:
		return
	var run := Run.new()
	run.job = job
	run.spot = spot
	_runs[squad_id] = run
	_ordered_at[squad_id] = Engine.get_physics_frames()
	playtest_event.emit(&"supply", {"what": "ordered", "team": squad.team, "squad": squad_id,
			"types": Array(spec.type_ids), "cost": job.cost})


## As much of the squad's losses as one hold takes and the bank pays for.
func _supply_spec(squad: SquadRecord) -> SquadSpec:
	var spec := SquadSpec.new()
	spec.display_name = "Supply %s" % squad.short_tag()
	spec.job = squad.job
	var room: float = CarryallFleet.carryall_type().cargo.volume
	var money: int = _production.economy.bank(squad.team)
	for id: String in losses(squad):
		var type: UnitStats = UnitCatalog.by_id(StringName(id))
		if type == null or type.flying:
			continue
		var size: float = Cargo.size_of(type)
		if size <= 0.0 or size > room + Cargo.EPSILON or type.cost > money:
			continue
		room -= size
		money -= type.cost
		spec.type_ids.append(id)
	return spec


## Looks after the runs on the lines: calls off one that isn't wanted before it is started, and sends a finished one.
func _dispatch() -> void:
	for squad_id: int in _runs.keys():
		var run: Run = _runs[squad_id]
		var job: ProductionLine.Job = run.job
		var squad: SquadRecord = job.reinforce
		if _production.has_job(squad.team, job):
			if not job.started() and not guard_spot(squad_id).is_finite():
				_production.cancel(squad.team, job.ticket)
				_runs.erase(squad_id)
				_ordered_at.erase(squad_id) # Nothing was sent: no wait for the next one.
				playtest_event.emit(&"supply", {"what": "called_off", "team": squad.team, "squad": squad_id})
			continue
		_runs.erase(squad_id)
		# Off its line: built, or else cancelled, taken off early by a player, or lost.
		if not job.done() or job.carryall == null or not is_instance_valid(job.carryall.unit) or not job.carryall.unit.alive:
			continue
		var spot: Vector3 = _destination(squad_id, run.spot)
		var order: Order = Order.deliver(squad.team, PackedInt32Array([job.carryall.unit.id]), spot)
		order.rush = _holds(squad.team, spot) # A carryall flies faster to a held point.
		var operation: Operation = _operations.operation_of(squad_id)
		order.from_operation = operation.id if operation != null else -1 # Not a direct order: pauses nothing.
		var sent: bool = _issuer.issue(order)
		playtest_event.emit(&"supply", {"what": "sent" if sent else "refused", "team": squad.team, "squad": squad_id,
				"to": spot})


## Where a finished run goes: the guard spot; if the squad has moved on, to one of its members; else where it was
## ordered for.
func _destination(squad_id: int, ordered_for: Vector3) -> Vector3:
	var spot: Vector3 = guard_spot(squad_id)
	if spot.is_finite():
		return spot
	var squad: SquadRecord = _squads.get_squad(squad_id)
	if squad != null:
		for id: int in squad.unit_ids:
			var unit: Unit = _registry.get_unit(id)
			if unit != null:
				return unit.global_position
	return ordered_for


func _holds(team: int, at: Vector3) -> bool:
	var point: CapturePoint = _captures.point_at(at)
	return point != null and point.owner == team
