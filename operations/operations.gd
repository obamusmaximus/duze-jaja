class_name Operations
extends Node
## The match's operations and the runner that carries them out on the fixed tick (`docs/mechanics/operations.md`): it
## turns each operation's current step into ordinary orders for its squads, through the `CommandIssuer`, and moves on
## once all of them are done with it. An order from anyone else to a squad (or to the carryall holding it) detaches
## that squad until those orders are done; then it rejoins at the current step. Players and AI change operations only with orders (`Order.save_operation` and the like),
## which the issuer hands to the methods here. Simulation: add it to the tree, then call `setup`. Group `operations`.
## A playtest probe (event `operation`).

signal playtest_event(event: StringName, data: Dictionary)
## An operation was made, edited, or its step, squads or pauses changed.
signal changed(operation: Operation)
signal removed(operation: Operation)

## Orders that, from anyone but the runner, detach the squads they reach until they are done. An ability only does so for
## a carryall (its ability replaces its orders).
const DIRECT: Array[Order.Kind] = [Order.Kind.MOVE, Order.Kind.ATTACK, Order.Kind.ATTACK_MOVE, Order.Kind.STOP,
		Order.Kind.DELIVER, Order.Kind.PICKUP, Order.Kind.LAND, Order.Kind.BOARD, Order.Kind.ABILITY, Order.Kind.ESCORT]

var stats: OperationStats

var _registry: UnitRegistry
var _issuer: CommandIssuer
var _squads: SquadRegistry
var _captures: CapturePoints
## Operation id to `Operation`.
var _by_id: Dictionary = {}
var _next_id: int = 1
var _wait: float = 0.0


func setup(registry: UnitRegistry, issuer: CommandIssuer, squads: SquadRegistry, captures: CapturePoints,
		operation_stats: OperationStats) -> void:
	_registry = registry
	_issuer = issuer
	_squads = squads
	_captures = captures
	stats = operation_stats
	issuer.operations = self
	issuer.issued.connect(_on_issued)
	squads.squad_removed.connect(_on_squad_removed)
	add_to_group(&"operations")
	add_to_group(&"playtest_probe")
	process_physics_priority = -80 # After units, vision and captures.


func get_operation(id: int) -> Operation:
	return _by_id.get(id)


func of_team(team: int) -> Array[Operation]:
	var out: Array[Operation] = []
	for operation: Operation in _by_id.values():
		if operation.team == team:
			out.append(operation)
	return out


## The operation a squad is assigned to, or null.
func operation_of(squad_id: int) -> Operation:
	for operation: Operation in _by_id.values():
		if operation.slots.has(squad_id):
			return operation
	return null


## Makes an operation (`id` 0) or replaces one's name, steps and squads. A squad is in one operation at a time: it
## leaves any other. Squads that aren't the team's are left out. Returns the id, or 0 if refused (no steps, or no such
## operation of the team). An edit keeps the progress unless the current step itself changed; an operation that had
## no squads starts from its first step.
func save(team: int, id: int, operation_name: String, steps: Array[OperationStep], squad_ids: PackedInt32Array) -> int:
	if steps.is_empty():
		return 0
	var operation: Operation = get_operation(id)
	if id != 0 and (operation == null or operation.team != team):
		return 0
	if operation == null:
		operation = Operation.new()
		operation.id = _next_id
		_next_id += 1
		operation.team = team
		_by_id[operation.id] = operation
	var before: OperationStep = operation.current()
	var unstaffed: bool = operation.slots.is_empty()
	operation.name = operation_name if operation_name != "" else "OPERATION %d" % operation.id
	operation.steps.assign(steps.map(func(each: OperationStep) -> OperationStep: return each.copy()))
	if unstaffed:
		operation.step = 0
	operation.step = mini(operation.step, operation.steps.size())
	var after: OperationStep = operation.current()
	if unstaffed or before == null or after == null or not before.same_as(after):
		operation.go = false
		for slot: Operation.Slot in operation.slots.values():
			slot.restart()
	var slots: Dictionary = {}
	for squad_id: int in squad_ids:
		var squad: SquadRecord = _squads.get_squad(squad_id)
		if squad == null or squad.team != team:
			continue
		var other: Operation = operation_of(squad_id)
		if other != null and other != operation:
			other.slots.erase(squad_id)
			changed.emit(other)
		slots[squad_id] = operation.slots.get(squad_id, Operation.Slot.new())
	operation.slots = slots
	_report(operation, "save")
	changed.emit(operation)
	return operation.id


## Ends an operation and forgets it. Its squads that weren't paused stop.
func end(team: int, id: int) -> bool:
	var operation: Operation = get_operation(id)
	if operation == null or operation.team != team:
		return false
	if not operation.is_done():
		_stop(operation, operation.squad_ids().duplicate())
	_by_id.erase(id)
	_report(operation, "end")
	removed.emit(operation)
	return true


## Pauses the operation for `squad_ids` (empty: all of its squads), which stop where they are; carryalls finish what
## they are doing. False if none of them was running.
func pause(team: int, id: int, squad_ids: PackedInt32Array) -> bool:
	var operation: Operation = get_operation(id)
	if operation == null or operation.team != team:
		return false
	var running := PackedInt32Array()
	for squad_id: int in (operation.squad_ids() if squad_ids.is_empty() else squad_ids):
		var slot: Operation.Slot = operation.slot(squad_id)
		if slot != null and not slot.paused:
			running.append(squad_id)
	if running.is_empty():
		return false
	if not operation.is_done():
		_stop(operation, running)
	for squad_id: int in running:
		var slot: Operation.Slot = operation.slot(squad_id)
		slot.paused = true
		slot.detached = false
		slot.waiting_on.clear()
	_report(operation, "pause")
	changed.emit(operation)
	return true


## Resumes paused squads (empty: all): they join the operation at its current step. False if none was paused.
func resume(team: int, id: int, squad_ids: PackedInt32Array) -> bool:
	var operation: Operation = get_operation(id)
	if operation == null or operation.team != team:
		return false
	var any: bool = false
	for squad_id: int in (operation.squad_ids() if squad_ids.is_empty() else squad_ids):
		var slot: Operation.Slot = operation.slot(squad_id)
		if slot != null and slot.paused:
			slot.paused = false
			slot.restart()
			any = true
	if any:
		_report(operation, "resume")
		changed.emit(operation)
	return any


## The commander's go. False unless the operation stands at a step that waits for it (wait, or guard).
func give_go(team: int, id: int) -> bool:
	var operation: Operation = get_operation(id)
	if operation == null or operation.team != team or not operation.waits_for_go():
		return false
	operation.go = true
	_report(operation, "go")
	return true


func _physics_process(delta: float) -> void:
	_wait -= delta
	if stats == null or _wait > 0.0:
		return
	_wait = stats.check_interval
	for operation: Operation in _by_id.values():
		_run(operation)


## One check of an operation: sends what its squads still need for the current step, or moves on when all that aren't
## paused are done with it.
func _run(operation: Operation) -> void:
	var now: OperationStep = operation.current()
	if now == null:
		return
	_rejoin(operation)
	var move := PackedInt32Array()
	var deliver := PackedInt32Array()
	var escort_only: bool = not _has_ground(operation)
	var flying: Array[Unit] = _flying_carriers(operation, now)
	var escorts: Dictionary = {} # Carryall id to the squadron members to send to escort it.
	var escorting: int = 0 # Squadrons spread over the carryalls in turn.
	var active: int = 0
	var done: bool = true
	for squad_id: int in operation.slots:
		var slot: Operation.Slot = operation.slot(squad_id)
		var squad: SquadRecord = _squads.get_squad(squad_id)
		if slot.is_off() or squad == null:
			continue
		active += 1
		if squad.squadron and not flying.is_empty():
			_escort_squad(slot, squad, flying[escorting % flying.size()], escorts)
			escorting += 1
			done = false
			continue
		# Every squad is stepped, done or not, so none waits for another to get its orders.
		var finished: bool = _step_squad(operation, now, slot, squad, escort_only, move, deliver)
		done = done and finished
	for ward_id: int in escorts:
		if not (escorts[ward_id] as PackedInt32Array).is_empty():
			_send(operation, Order.escort(operation.team, escorts[ward_id], ward_id))
	if not deliver.is_empty():
		_send(operation, Order.deliver(operation.team, deliver, now.position))
	if not move.is_empty():
		_send(operation, _order_for(operation.team, now, move))
	if active == 0 or not done or not move.is_empty() or not deliver.is_empty():
		return
	operation.step += 1
	operation.go = false
	for slot: Operation.Slot in operation.slots.values():
		slot.restart()
	_report(operation, "done" if operation.is_done() else "step")
	changed.emit(operation)


## Detached squads whose direct orders are all done (every unit they wait for idle, dead or gone) rejoin: they get the
## current step's order afresh.
func _rejoin(operation: Operation) -> void:
	var any: bool = false
	for slot: Operation.Slot in operation.slots.values():
		if not slot.detached or _busy(slot.waiting_on):
			continue
		slot.detached = false
		slot.waiting_on.clear()
		slot.restart()
		any = true
	if any:
		_report(operation, "rejoined")
		changed.emit(operation)


func _busy(ids: PackedInt32Array) -> bool:
	for id: int in ids:
		var unit: Unit = _registry.get_unit(id)
		if unit != null and unit.alive and not unit.orders.is_idle():
			return true
	return false


## Whether `squad` is done with the step. Adds to `move` and `deliver` the units that need the step's order now.
func _step_squad(operation: Operation, now: OperationStep, slot: Operation.Slot, squad: SquadRecord,
		escort_only: bool, move: PackedInt32Array, deliver: PackedInt32Array) -> bool:
	if now.kind == OperationStep.Kind.WAIT_GO:
		return operation.go
	if now.kind == OperationStep.Kind.LAND and not squad.squadron:
		return true
	var point: CapturePoint = null
	if now.kind == OperationStep.Kind.CAPTURE and _captures != null:
		point = _captures.point_at(now.position)
		if point != null and point.owner == operation.team:
			return true
	var carriers: Array[Unit] = _carriers(squad)
	if squad.aboard or squad.held > 0 or not carriers.is_empty():
		# Still in a hold, whatever the step: its carryalls take it to the step's spot once it is all built.
		slot.carried = true
		if now.kind != OperationStep.Kind.LAND and not carriers.any(_is_building):
			for carrier: Unit in carriers:
				if _needs(slot, carrier):
					deliver.append(carrier.id)
		return false
	if now.kind == OperationStep.Kind.DELIVER and slot.carried:
		return true
	var members: Array[Unit] = _members(squad)
	if now.kind == OperationStep.Kind.LAND:
		return _land(slot, members, move)
	var holds: bool = now.kind in [OperationStep.Kind.CAPTURE, OperationStep.Kind.GUARD]
	var radius: float = stats.guard_radius
	if point != null:
		radius = _captures.stats.zone_radius()
	var arrived: bool = true
	var seated: int = 0
	var seated_there: bool = false
	for unit: Unit in members:
		if _issuer.seats.is_inhabited(unit):
			seated += 1
			seated_there = seated_there or _flat_distance(unit, now.position) <= radius
			continue
		if squad.led_id != 0:
			continue # The player leading the squadron takes it there.
		var away: bool = holds and not unit.is_flying() and _flat_distance(unit, now.position) > radius
		if not slot.sent.has(unit.id) or (away and _needs(slot, unit)):
			slot.sent[unit.id] = Engine.get_physics_frames()
			move.append(unit.id)
			arrived = false
		elif not unit.orders.is_idle():
			arrived = false
	if seated > 0 and (squad.led_id != 0 or seated == members.size()):
		arrived = seated_there # Nobody left to judge by but the player.
	match now.kind:
		OperationStep.Kind.GUARD:
			return operation.go
		OperationStep.Kind.CAPTURE:
			# Done when the point is the team's (above). Aircraft alone can't take it, so for them arriving is enough.
			return arrived and (point == null or escort_only)
	return arrived


## The carryalls flying (or about to fly) the operation's ground squads to this step, which its squadrons escort
## instead of flying the step on their own. None at a wait or land step.
func _flying_carriers(operation: Operation, now: OperationStep) -> Array[Unit]:
	var out: Array[Unit] = []
	if now.kind == OperationStep.Kind.WAIT_GO or now.kind == OperationStep.Kind.LAND:
		return out
	var squadrons: bool = false
	for squad_id: int in operation.slots:
		var squad: SquadRecord = _squads.get_squad(squad_id)
		squadrons = squadrons or (squad != null and squad.squadron and not operation.slot(squad_id).paused)
	if not squadrons:
		return out
	for squad_id: int in operation.slots:
		var squad: SquadRecord = _squads.get_squad(squad_id)
		if squad == null or squad.squadron or operation.slot(squad_id).paused:
			continue
		for carrier: Unit in _carriers(squad):
			if not _is_building(carrier) and not out.has(carrier):
				out.append(carrier)
	return out


## A squadron escorts `ward` while it carries the ground squads: the members not already on it are added to
## `escorts`. Its step order is given afresh once nothing is carried any more.
func _escort_squad(slot: Operation.Slot, squad: SquadRecord, ward: Unit, escorts: Dictionary) -> void:
	var ids: PackedInt32Array = escorts.get(ward.id, PackedInt32Array())
	for unit: Unit in _members(squad):
		slot.sent.erase(unit.id)
		if _issuer.seats.is_inhabited(unit) or squad.led_id != 0:
			continue
		var order: Order = unit.orders.current()
		if order == null or order.kind != Order.Kind.ESCORT or order.target_unit_id != ward.id:
			ids.append(unit.id)
	escorts[ward.id] = ids


## Aircraft land and the step is done once all are down. One a player flies isn't waited for.
func _land(slot: Operation.Slot, members: Array[Unit], move: PackedInt32Array) -> bool:
	var down: bool = true
	for unit: Unit in members:
		if unit.landing == null or _issuer.seats.is_inhabited(unit) or unit.landing.is_down():
			continue
		down = false
		if _needs(slot, unit):
			move.append(unit.id)
	return down


## Whether `unit` should be given the order now: it hasn't had it, or it stands idle with it long enough that it is
## worth asking again. Notes it as sent if so.
func _needs(slot: Operation.Slot, unit: Unit) -> bool:
	var frame: int = Engine.get_physics_frames()
	if slot.sent.has(unit.id):
		var since: float = float(frame - int(slot.sent[unit.id])) / Engine.physics_ticks_per_second
		if not unit.orders.is_idle() or since < stats.resend_delay:
			return false
	slot.sent[unit.id] = frame
	return true


func _order_for(team: int, now: OperationStep, ids: PackedInt32Array) -> Order:
	var order: Order
	match now.kind:
		OperationStep.Kind.LAND:
			return Order.land(team, ids)
		OperationStep.Kind.ATTACK_MOVE, OperationStep.Kind.CAPTURE, OperationStep.Kind.GUARD:
			order = Order.attack_move(team, ids, now.position)
		_:
			order = Order.move(team, ids, now.position)
	order.keep_pace = true
	return order


func _send(operation: Operation, order: Order) -> void:
	order.from_operation = operation.id
	_issuer.issue(order)


## Stops the units on the map of the squads in `squad_ids` that are on the operation (detached ones keep their orders).
func _stop(operation: Operation, squad_ids: PackedInt32Array) -> void:
	var ids := PackedInt32Array()
	for squad_id: int in squad_ids:
		var squad: SquadRecord = _squads.get_squad(squad_id)
		if squad != null and not operation.slot(squad_id).is_off():
			ids.append_array(squad.unit_ids)
	if not ids.is_empty():
		_send(operation, Order.stop(operation.team, ids))


func _on_issued(order: Order) -> void:
	if order.from_operation != 0 or not DIRECT.has(order.kind):
		return
	var reached: Dictionary = {} # Squad id to the ordered units it now waits for.
	for id: int in order.unit_ids:
		var unit: Unit = _registry.get_unit(id)
		if unit == null or unit.team != order.team or _issuer.seats.is_inhabited(unit):
			continue
		if order.kind == Order.Kind.ABILITY and unit.carryall == null:
			continue
		if unit.squad_id != 0:
			_note_reached(reached, unit.squad_id, unit.id)
		if unit.carryall != null:
			for entry: CargoEntry in unit.cargo.entries:
				if entry.squad_id != 0:
					_note_reached(reached, entry.squad_id, unit.id)
	for squad_id: int in reached:
		var operation: Operation = operation_of(squad_id)
		if operation == null or operation.is_done() or operation.slot(squad_id).paused:
			continue
		var slot: Operation.Slot = operation.slot(squad_id)
		var fresh: bool = not slot.detached
		slot.detached = true
		for id: int in reached[squad_id]:
			if not slot.waiting_on.has(id):
				slot.waiting_on.append(id)
		if fresh:
			_report(operation, "detached")
			changed.emit(operation)


static func _note_reached(reached: Dictionary, squad_id: int, unit_id: int) -> void:
	if not reached.has(squad_id):
		reached[squad_id] = PackedInt32Array()
	var ids: PackedInt32Array = reached[squad_id]
	if not ids.has(unit_id):
		ids.append(unit_id)
	reached[squad_id] = ids


func _on_squad_removed(squad: SquadRecord) -> void:
	var operation: Operation = operation_of(squad.id)
	if operation != null:
		operation.slots.erase(squad.id)
		changed.emit(operation)


func _has_ground(operation: Operation) -> bool:
	for squad_id: int in operation.slots:
		var squad: SquadRecord = _squads.get_squad(squad_id)
		if squad != null and not squad.squadron and not operation.slot(squad_id).is_off():
			return true
	return false


func _members(squad: SquadRecord) -> Array[Unit]:
	var out: Array[Unit] = []
	for id: int in squad.unit_ids:
		var unit: Unit = _registry.get_unit(id)
		if unit != null and unit.alive:
			out.append(unit)
	return out


## The carryalls with any of the squad in their holds (guard supply flies its own). Searched only while the squad may be in one.
func _carriers(squad: SquadRecord) -> Array[Unit]:
	var out: Array[Unit] = []
	if not squad.aboard and squad.held == 0:
		return out
	for unit: Unit in _registry.all_units():
		if unit.alive and unit.team == squad.team and unit.carryall != null \
				and unit.cargo.entries.any(func(entry: CargoEntry) -> bool: return entry.squad_id == squad.id and not entry.supply):
			out.append(unit)
	return out


static func _is_building(carrier: Unit) -> bool:
	return carrier.carryall.building


static func _flat_distance(unit: Unit, to: Vector3) -> float:
	return Vector2(to.x - unit.global_position.x, to.z - unit.global_position.z).length()


func _report(operation: Operation, what: String) -> void:
	playtest_event.emit(&"operation", {"what": what, "operation": operation.to_dict()})
