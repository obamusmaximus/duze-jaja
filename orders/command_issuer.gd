class_name CommandIssuer
extends Node
## The only way into the game: players' views, the AI and (later) the network send `Order`s to `issue()`. It refuses
## units that aren't the issuing team's, spreads group moves into a loose block (Formation), and gives each unit its
## own order (replacing its queue, or appended when queued). A player also takes over a unit here (`inhabit`, `leave`,
## held in `seats`) and streams its controls to `pilot()`; an inhabited unit takes no other orders.
## Simulation side. A playtest probe (event `order`).

signal playtest_event(event: StringName, data: Dictionary)
## An order was accepted and handed to its units.
signal issued(order: Order)

@export var stats: OrderStats

## Set by a level that has an economy; produce and cancel orders are refused without it.
var production: Production
## Set by a level with a squad registry; forming squads is refused without it.
var squads: SquadRegistry
## Set by a level with mothership Explorer pads; Explorer build and load orders are refused without it.
var explorers: ExplorerYard
## Set by a level with capture points; a carryall's move onto one its team holds becomes a capture run.
var captures: CapturePoints
## Set by a level with map markers; marker orders are refused without it.
var markers: MapMarkers
## Set by `Operations`; operation orders are refused without it.
var operations: Operations
## Set by a level playing a match trial; opening orders are refused without it.
var trial: MatchTrial
## Who inhabits which unit; made in `setup`. Views read it and follow its signals.
var seats: PilotSeats

var _registry: UnitRegistry
## The last `Order.formation_id` given out.
var _formations: int = 0


func setup(registry: UnitRegistry) -> void:
	_registry = registry
	seats = PilotSeats.new(registry)
	add_to_group(&"playtest_probe")
	add_to_group(&"command_issuer")


## Carries out `order`. False if it was refused (no units of the issuing team, or no valid target).
func issue(order: Order) -> bool:
	if order.kind == Order.Kind.PRODUCE or order.kind == Order.Kind.CANCEL:
		return _issue_production(order)
	if order.kind in [Order.Kind.BUILD_EXPLORER, Order.Kind.CANCEL_EXPLORER, Order.Kind.LOAD_EXPLORER]:
		return _issue_explorer(order)
	if order.kind == Order.Kind.MARKER or order.kind == Order.Kind.CLEAR_MARKER:
		return _issue_marker(order)
	if order.kind in [Order.Kind.SAVE_OPERATION, Order.Kind.END_OPERATION, Order.Kind.PAUSE_OPERATION,
			Order.Kind.RESUME_OPERATION, Order.Kind.GO_OPERATION]:
		return _issue_operation(order)
	if order.kind == Order.Kind.OPENING:
		return _issue_opening(order)
	if order.kind == Order.Kind.INHABIT or order.kind == Order.Kind.LEAVE:
		return _issue_seat(order)
	if order.kind == Order.Kind.LAND and order.unit_ids.size() == 1 and order.unit_ids[0] == seats.unit_id_of(order.team):
		return _toggle_autopilot(order)
	var units: Array[Unit] = _own_units(order)
	if units.is_empty():
		return false
	match order.kind:
		Order.Kind.ABILITY:
			units = _use_abilities(units, order)
			if units.is_empty():
				return false # None of them has an ability ready.
		Order.Kind.LAND:
			units = _send_to_airfields(units, order)
			if units.is_empty():
				return false # None of them can use a pad, or the team has no such airfield.
		Order.Kind.FORM_SQUAD:
			units = units.filter(SquadRegistry.can_join)
			if squads == null or units.is_empty():
				return false # Only carryalls and Explorers, or no squads in this level.
			squads.form(units)
		Order.Kind.STOP:
			for unit: Unit in units:
				unit.orders.clear()
		Order.Kind.ATTACK:
			var target: Unit = _registry.get_unit(order.target_unit_id)
			if target == null or not target.is_enemy_of(order.team) or not _team_knows(order.team, target):
				return false # Only a unit the team knows of can be ordered attacked.
			var able: int = 0
			var wings: Dictionary = {} # Squad id to the order group its aircraft share.
			for unit: Unit in units:
				if not unit.can_attack(target):
					continue # Ground units can't attack a flyer; the rest of the selection still goes.
				var own: Order = order.for_unit(unit.id, target.global_position)
				if unit.is_flying() and unit.squad != null:
					if not wings.has(unit.squad_id):
						wings[unit.squad_id] = _next_formation()
					own.formation_id = wings[unit.squad_id]
				_give(unit, own)
				able += 1
			if able == 0:
				return false
		Order.Kind.ESCORT:
			units = _send_escorts(units, order)
			if units.is_empty():
				return false # No such own unit, or the units named were only the ward.
		Order.Kind.DELIVER:
			units = _loaded_carryalls(units)
			if units.is_empty() or not _lands_on_land(order.target_position):
				return false
			_move_group(units, order)
		Order.Kind.PICKUP:
			units = units.filter(func(unit: Unit) -> bool: return unit.carryall != null and unit.cargo.entries.is_empty())
			if units.is_empty() or not _lands_on_land(order.target_position):
				return false
			_move_group(units, order)
		Order.Kind.BOARD:
			units = _send_aboard(units, order)
			if units.is_empty():
				return false # No such carryall waiting, or none of them can board it.
		Order.Kind.MOVE, Order.Kind.ATTACK_MOVE:
			units = _reachable(units, order.target_position)
			if units.is_empty():
				return false # Every unit is on another land mass: no search would find a way across the sea.
			var rest: Array[Unit] = units
			var held: CapturePoint = captures.point_at(order.target_position) if captures != null else null
			if order.kind == Order.Kind.MOVE and held != null and held.owner == order.team:
				_capture_run(units.filter(func(unit: Unit) -> bool: return unit.carryall != null), order)
				rest = units.filter(func(unit: Unit) -> bool: return unit.carryall == null)
			# Flyers and ground units form up apart: each layer spaces itself by its own sizes.
			_move_group(rest.filter(func(unit: Unit) -> bool: return not unit.is_flying()), order)
			_move_air(rest.filter(func(unit: Unit) -> bool: return unit.is_flying()), order)
	playtest_event.emit(&"order", {
		"kind": order.kind_name(), "target": order.target_position, "target_unit": order.target_unit_id,
		"units": units.size(), "queued": order.queued,
	})
	issued.emit(order)
	return true


## The control channel: this tick's controls for the unit the input's team inhabits. False (and nothing changes) for
## any other unit.
func pilot(input: PilotInput) -> bool:
	return seats.steer(input)


## Taking over a unit, or leaving it.
func _issue_seat(order: Order) -> bool:
	var unit_id: int = 0
	var done: bool = false
	if order.kind == Order.Kind.LEAVE:
		unit_id = seats.unit_id_of(order.team)
		done = seats.leave(order.team)
	elif order.unit_ids.size() == 1:
		unit_id = order.unit_ids[0]
		done = seats.enter(order.team, _registry.get_unit(unit_id), order.lead_wing)
	if done:
		playtest_event.emit(&"order", {"kind": order.kind_name(), "unit": unit_id})
		issued.emit(order)
	return done


## The player's own flown unit: the autopilot takes it to an airfield, or hands it back.
func _toggle_autopilot(order: Order) -> bool:
	var unit: Unit = _registry.get_unit(order.unit_ids[0])
	if unit == null or unit.landing == null:
		return false
	if seats.is_on_autopilot(order.team):
		seats.release_autopilot(order.team)
	else:
		var field: Airfield = Airfield.nearest_for(unit, order.airfield_id)
		if field == null:
			return false
		seats.engage_autopilot(order.team)
		var own: Order = order.for_unit(unit.id, field.global_position)
		own.airfield_id = field.airfield_id
		own.queued = false
		unit.orders.replace(own)
	playtest_event.emit(&"order", {"kind": order.kind_name(), "unit": unit.id, "autopilot": seats.is_on_autopilot(order.team)})
	issued.emit(order)
	return true


## Gives every unit but the ward its own escort order; a squadron's members share one order group (their V round the
## ward). Returns them.
func _send_escorts(units: Array[Unit], order: Order) -> Array[Unit]:
	var sent: Array[Unit] = []
	var ward: Unit = _registry.get_unit(order.target_unit_id)
	if ward == null or not ward.alive or ward.team != order.team:
		return sent
	var wings: Dictionary = {} # Squad id to the order group its aircraft share.
	for unit: Unit in units:
		if unit == ward:
			continue
		var own: Order = order.for_unit(unit.id, Vector3.ZERO)
		if unit.is_flying() and unit.squad != null:
			if not wings.has(unit.squad_id):
				wings[unit.squad_id] = _next_formation()
			own.formation_id = wings[unit.squad_id]
		_give(unit, own)
		sent.append(unit)
	return sent


## Gives each unit that uses pads its own land order, spreading them over the airfields' free pads. Returns them.
func _send_to_airfields(units: Array[Unit], order: Order) -> Array[Unit]:
	var sent: Array[Unit] = []
	var promised: Dictionary = {}
	for unit: Unit in units:
		if unit.landing == null:
			continue
		var field: Airfield = Airfield.nearest_for(unit, order.airfield_id, promised)
		if field == null:
			continue
		promised[field] = int(promised.get(field, 0)) + 1
		var own: Order = order.for_unit(unit.id, field.global_position)
		own.airfield_id = field.airfield_id
		_give(unit, own)
		sent.append(unit)
	return sent


## A block of destinations round the order's point, one per unit. A flyer's is kept far enough inside the map.
func _move_group(units: Array[Unit], order: Order) -> void:
	if units.is_empty():
		return
	var slots: PackedVector3Array = Formation.slots(_positions(units), order.target_position, _spacing(units),
		_rear(units))
	for i: int in units.size():
		var point: Vector3 = slots[i]
		var autopilot: FlightAutopilot = units[i].movement.autopilot
		if autopilot != null:
			point = _registry.map.air.clamp_point(point, autopilot.edge_margin())
		_give(units[i], order.for_unit(units[i].id, point))


## Flyers' destinations: each squadron among them arrives as a V round one point, the rest as a loose block. With
## several such groups, the groups themselves are spread like a block of units.
func _move_air(units: Array[Unit], order: Order) -> void:
	var squadrons: Dictionary = {} # Squad id to its members here.
	var loose: Array[Unit] = []
	for unit: Unit in units:
		if unit.squad == null:
			loose.append(unit)
		else:
			(squadrons.get_or_add(unit.squad_id, []) as Array).append(unit)
	var wings: Array = []
	for id: int in squadrons:
		var members: Array = squadrons[id]
		if members.size() < 2:
			loose.append(members[0])
			continue
		# In the squadron's own order: the first of them leads.
		var ids: PackedInt32Array = (members[0] as Unit).squad.unit_ids
		members.sort_custom(func(a: Unit, b: Unit) -> bool: return ids.find(a.id) < ids.find(b.id))
		wings.append(members)
	if wings.is_empty():
		_move_group(units, order)
		return
	var centres := PackedVector3Array()
	var width: float = 0.0
	for members: Array in wings:
		centres.append(_centre(members))
		width = maxf(width, ceili((members.size() - 1) * 0.5) * stats.squadron_side * 2.0 + stats.squadron_side)
	if not loose.is_empty():
		centres.append(_centre(loose))
		width = maxf(width, ceili(sqrt(float(loose.size()))) * _spacing(loose))
	var points: PackedVector3Array = Formation.slots(centres, order.target_position, width)
	for i: int in wings.size():
		_move_v(wings[i], centres[i], points[i], order)
	if not loose.is_empty():
		var rest: Order = order.for_unit(0, points[points.size() - 1])
		_move_group(loose, rest)


func _move_v(members: Array, from: Vector3, target: Vector3, order: Order) -> void:
	var forward := Vector3(target.x - from.x, 0.0, target.z - from.z)
	forward = forward.normalized() if forward.length() > 0.01 else Vector3.FORWARD
	var formation: int = _next_formation()
	for i: int in members.size():
		var unit: Unit = members[i]
		var point: Vector3 = target + Formation.v_offset(i, forward, stats.squadron_back, stats.squadron_side)
		point = _registry.map.air.clamp_point(point, unit.movement.autopilot.edge_margin())
		var own: Order = order.for_unit(unit.id, point)
		own.formation_id = formation
		_give(unit, own)


func _next_formation() -> int:
	_formations += 1
	return _formations


func _centre(units: Array) -> Vector3:
	var sum := Vector3.ZERO
	for unit: Unit in units:
		sum += unit.global_position
	return sum / units.size()


## Carryalls moved onto a capture point their team holds fly there faster. Loaded ones land and unload there by themselves.
func _capture_run(carryalls: Array[Unit], order: Order) -> void:
	var run: Order = order.for_unit(0, order.target_position)
	run.rush = true
	var loaded: Array[Unit] = _loaded_carryalls(carryalls)
	if not loaded.is_empty() and _lands_on_land(order.target_position):
		run.kind = Order.Kind.DELIVER
		_move_group(loaded, run)
		carryalls = carryalls.filter(func(unit: Unit) -> bool: return not loaded.has(unit))
	run.kind = Order.Kind.MOVE
	_move_group(carryalls, run)


## Sends the units that could board the waiting carryall the order names to it. Returns them.
func _send_aboard(units: Array[Unit], order: Order) -> Array[Unit]:
	var sent: Array[Unit] = []
	var ride: Unit = _registry.get_unit(order.target_unit_id)
	if ride == null or ride.team != order.team or ride.carryall == null or not ride.carryall.accepting():
		return sent
	for unit: Unit in _reachable(units, ride.ground_point()):
		if ride.carryall.can_board(unit):
			_give(unit, order.for_unit(unit.id, ride.ground_point()))
			sent.append(unit)
	return sent


## Squad production: no units involved. The team's own bank pays, the team's own lines build.
func _issue_production(order: Order) -> bool:
	if production == null:
		return false
	var done: bool
	if order.kind == Order.Kind.PRODUCE:
		done = production.queue(order.team, order.squad_spec, order.line) != 0
	else:
		done = production.cancel(order.team, order.ticket)
	if done:
		issued.emit(order)
	return done


## The mothership's Explorer pad: no units involved, the team's own pad and bank.
func _issue_explorer(order: Order) -> bool:
	if explorers == null:
		return false
	var done: bool
	match order.kind:
		Order.Kind.BUILD_EXPLORER:
			done = explorers.build(order.team)
		Order.Kind.CANCEL_EXPLORER:
			done = explorers.cancel(order.team)
		_:
			done = explorers.load_units(order.team, order.type_id, order.count)
	if done:
		issued.emit(order)
	return done


## Map markers: data on the team's board, no units involved.
func _issue_marker(order: Order) -> bool:
	if markers == null:
		return false
	var done: bool = true
	if order.kind == Order.Kind.MARKER:
		done = markers.place(order.team, order.marker_kind, order.target_position) != 0
	else:
		done = markers.remove(order.team, order.marker_id)
	if done:
		playtest_event.emit(&"order", {"kind": order.kind_name(), "target": order.target_position, "marker": order.marker_kind})
		issued.emit(order)
	return done


## A match's opening: the team's whole plan at once.
func _issue_opening(order: Order) -> bool:
	if trial == null or not trial.open(order.team, order.opening_plan):
		return false
	playtest_event.emit(&"order", {"kind": order.kind_name(), "team": order.team, "opening": order.opening_plan.to_dict()})
	issued.emit(order)
	return true


## Operations: the team's own data, no units named.
func _issue_operation(order: Order) -> bool:
	if operations == null:
		return false
	var done: bool = false
	match order.kind:
		Order.Kind.SAVE_OPERATION:
			var id: int = operations.save(order.team, order.operation_id, order.operation_name, order.operation_steps,
					order.squad_ids)
			done = id != 0
			if done:
				order.operation_id = id
		Order.Kind.END_OPERATION:
			done = operations.end(order.team, order.operation_id)
		Order.Kind.PAUSE_OPERATION:
			done = operations.pause(order.team, order.operation_id, order.squad_ids)
		Order.Kind.RESUME_OPERATION:
			done = operations.resume(order.team, order.operation_id, order.squad_ids)
		Order.Kind.GO_OPERATION:
			done = operations.give_go(order.team, order.operation_id)
	if done:
		issued.emit(order)
	return done


func _own_units(order: Order) -> Array[Unit]:
	var units: Array[Unit] = []
	for id: int in order.unit_ids:
		var unit: Unit = _registry.get_unit(id)
		if unit and unit.team == order.team and not seats.is_inhabited(unit):
			units.append(unit)
	return units


## The units that can walk to `target`: those of its land region, flyers, amphibious units and any unit not on mapped
## ground. Nothing is filtered where the grid is not built or the target is off the land.
func _reachable(units: Array[Unit], target: Vector3) -> Array[Unit]:
	var grid := get_tree().get_first_node_in_group(&"map_grid") as MapGrid
	if grid == null or not grid.is_built():
		return units
	var want: int = grid.region_at_point(target, 24)
	if want == 0:
		return units
	var able: Array[Unit] = []
	for unit: Unit in units:
		var has: int = 0 if unit.is_flying() or unit.stats.amphibious else grid.region_at_point(unit.global_position)
		if has == 0 or has == want:
			able.append(unit)
	return able


## The units among `units` whose ability was ready and is now used.
func _use_abilities(units: Array[Unit], order: Order) -> Array[Unit]:
	var out: Array[Unit] = []
	for unit: Unit in units:
		if unit.ability != null and unit.ability.use(order.target_position, order.target_unit_id):
			out.append(unit)
	return out


## The carryalls among `units` that have something aboard to deliver.
func _loaded_carryalls(units: Array[Unit]) -> Array[Unit]:
	var out: Array[Unit] = []
	for unit: Unit in units:
		if unit.carryall != null and not unit.cargo.entries.is_empty():
			out.append(unit)
	return out


## Whether a carryall can set down at `point`: walkable ground of some land mass is near it (any point if the map
## isn't built).
func _lands_on_land(point: Vector3) -> bool:
	var grid := get_tree().get_first_node_in_group(&"map_grid") as MapGrid
	return grid == null or not grid.is_built() or grid.region_at_point(point, 24) != 0


func _give(unit: Unit, order: Order) -> void:
	if order.keep_pace and not unit.is_flying() and unit.squad != null:
		order.pace = _squad_pace(unit.squad)
	if order.queued:
		unit.orders.append(order)
	else:
		unit.orders.replace(order)


## The speed of a squad's slowest ground unit on the map.
func _squad_pace(squad: SquadRecord) -> float:
	var slowest: float = INF
	for id: int in squad.unit_ids:
		var member: Unit = _registry.get_unit(id)
		if member != null and not member.is_flying():
			slowest = minf(slowest, member.stats.speed)
	return slowest if is_finite(slowest) else 0.0


func _positions(units: Array[Unit]) -> PackedVector3Array:
	var points := PackedVector3Array()
	for unit: Unit in units:
		points.append(unit.global_position)
	return points


## Which of `units` take the rear rows of a group move (`UnitStats.rear_rank`).
func _rear(units: Array[Unit]) -> PackedByteArray:
	var flags := PackedByteArray()
	flags.resize(units.size())
	for i: int in units.size():
		flags[i] = 1 if units[i].stats.rear_rank else 0
	return flags


func _spacing(units: Array[Unit]) -> float:
	var radius: float = 0.0
	for unit: Unit in units:
		radius = maxf(radius, unit.stats.radius)
	return radius * 2.0 * stats.formation_spacing


func _team_knows(team: int, target: Unit) -> bool:
	return _registry.vision == null or _registry.vision.of_team(team).knows(target.id)
