class_name Carryall
extends RefCounted
## What makes a flying unit with a hold a carryall (`docs/mechanics/carryall.md`): it sits on a mothership pad while its
## squad is built into the hold, delivers by landing and unloading round itself, then flies back to land on a
## mothership pad (`Landing`, as any flyer does). Its deploy ability sets it down where it is, unloads and stays
## there (seeing far into the air) until the ability again lifts it; empty, the ability lands it to take ground units
## aboard (a pick-up order; they come with board orders) until it is full. A deployed carryall takes boarders too.
## Its side gunners
## (infantry aboard) shoot ground enemies. Simulation: the `Unit` steps it from `think`, and the `OrderBrain` asks it
## for the velocity of a delivery. On the autopilot a carryall only moves in x and z at its cruise height
## (`UnitMovement` altitude); a player flies it freely with the hover controls (`HoverModel`).

## The carryall left a pad (a production line loading it stops, `Production`).
signal took_off
## A deploy or pick-up ended and it is back at cruise height (a pilot riding along gets the controls back).
signal flying_again(unit: Unit)

## What the strategy view and the commander read: where a carryall stands in its work.
enum State { IDLE, LOADING, DELIVERING, RETURNING, FOLLOWING, BOARDING, DEPLOYED }
## `BOARD` is a pick-up's wait on the ground, `DEPLOYED` a deploy's after unloading.
enum Phase { FLY, DESCEND, UNLOAD, BOARD, DEPLOYED, LIFT }

## The smallest room a unit takes in a hold (infantry): with less than this free, the hold is full.
const SMALLEST_SIZE: float = 1.0

var unit: Unit
var stats: CarryallStats
var squads: SquadRegistry
## It sat on a pad at its last tick.
var docked: bool = false
## A production line is still adding units to its hold.
var building: bool = false
## The current delivery is done (the brain finishes the order).
var delivery_finished: bool = false

var _phase: Phase = Phase.FLY
## The current delivery is a deploy (`Order.stay`): it stays set down after unloading.
var _stay: bool = false
var _land_point: Vector3 = Vector3.ZERO
var _timer: float = 0.0
var _unloaded: int = 0
var _unload_total: int = 0
var _deployed_squads: Dictionary = {}
## Gunner entry to seconds until it fires again.
var _cooldowns: Dictionary = {}
var _near: Array[Unit] = []


func _init(body: Unit, carryall_stats: CarryallStats) -> void:
	unit = body
	stats = carryall_stats


## Sits the carryall on a free pad of `field` (the fleet calls this right after spawning it). False if none is free.
func dock(field: Airfield) -> bool:
	var pad: Pad = field.request_pad(unit.id)
	if pad == null:
		field.release(unit.id)
		return false
	unit.landing.dock(field, pad)
	docked = true
	return true


## On a pad, empty, with nothing to do: a production line may build a new squad into it.
func ready_to_load() -> bool:
	return not building and unit.landing.is_down() and unit.orders.is_idle() and unit.cargo.entries.is_empty()


func state() -> State:
	if building:
		return State.LOADING
	var order: Order = unit.orders.current()
	if order == null:
		return State.IDLE
	if order.kind == Order.Kind.DELIVER:
		return State.DEPLOYED if order.stay else State.DELIVERING
	if order.kind == Order.Kind.PICKUP:
		return State.BOARDING
	return State.RETURNING if order.returning else State.FOLLOWING


## The carryall's own tick, before its movement decision: notes leaving a pad, and fires the guns.
func step(delta: float) -> void:
	if unit.landing.is_down():
		docked = true
	elif docked:
		docked = false
		building = false
		took_off.emit()
	_fire_gunners(delta)


## A player has the controls: any delivery is dropped.
func take_controls() -> void:
	delivery_finished = false
	_phase = Phase.FLY
	unit.movement.altitude_override = NAN
	unit.speed_boost = 1.0
	_deploy_squads()


## Whether the ability (F) does anything now. On a pick-up: always. Deployed: once it has unloaded (it packs up).
## Else the carryall is in the air, not delivering, and over ground it can set down on.
func can_use_ability() -> bool:
	if building or unit.landing.holds_craft():
		return false
	var order: Order = unit.orders.current()
	if order != null and order.kind == Order.Kind.DELIVER:
		return is_deployed()
	if order != null and order.kind == Order.Kind.PICKUP:
		return true
	var map: MapGrid = unit.registry.map
	if map == null or not map.is_built():
		return true
	var rings: int = ceili(stats.deploy_reach / map.stats.cell_size)
	return map.nearest_walkable(map.cell_of(unit.global_position), rings).x >= 0


## The ability. Deployed, or set down on a pick-up: packs up (lifts off with whatever is aboard and hovers). With
## units aboard in the air: deploys here (lands, unloads and stays). Empty: lands here to take units aboard; on that
## pick-up before it has set down, it calls it off. Its other orders are dropped.
func use_ability() -> void:
	var order: Order = unit.orders.current()
	var ids := PackedInt32Array([unit.id])
	if is_deployed() or (order != null and order.kind == Order.Kind.PICKUP and _phase == Phase.BOARD):
		_pack_up()
	elif order != null and order.kind == Order.Kind.PICKUP:
		unit.orders.clear()
	elif not unit.cargo.entries.is_empty():
		var deploy: Order = Order.deliver(unit.team, ids, unit.global_position)
		deploy.stay = true
		unit.orders.replace(deploy)
	else:
		unit.orders.replace(Order.pickup(unit.team, ids, unit.global_position))


## Set down by its deploy, done unloading, and staying until the ability lifts it.
func is_deployed() -> bool:
	var order: Order = unit.orders.current()
	return _phase == Phase.DEPLOYED and order != null and order.kind == Order.Kind.DELIVER


## Sitting on the ground (or still waiting there to lift) for a delivery, deploy or pick-up.
func is_set_down() -> bool:
	return _phase in [Phase.UNLOAD, Phase.BOARD, Phase.DEPLOYED] \
		or (_phase == Phase.LIFT and not is_nan(unit.movement.altitude_override))


## Its sensor range against signature 1, for flyers (`air`) or for ground units and ground. Deployed, it sees much
## further into the air.
func sensor_reach(air: bool) -> float:
	if not air:
		return stats.ground_sensor_range
	return stats.deployed_air_sensor_range if is_deployed() else stats.air_sensor_range


func _pack_up() -> void:
	_phase = Phase.LIFT
	_timer = 0.0


## On a pick-up and not yet lifting off again, or deployed: units can be ordered aboard.
func accepting() -> bool:
	var order: Order = unit.orders.current()
	return (order != null and order.kind == Order.Kind.PICKUP and _phase != Phase.LIFT) or is_deployed()


## Whether `other` could come aboard as the hold stands: an own ground unit that fits in the room left.
func can_board(other: Unit) -> bool:
	return other != unit and other.team == unit.team and not other.is_flying() and unit.cargo.can_load(other.stats)


## How close (metres, flat) between middles `other` must get to step aboard.
func boarding_reach(other: Unit) -> float:
	return unit.stats.radius + other.stats.radius + stats.board_reach


## The brain started `order` (null: it went idle): a flight height held for landing is let go. A delivery to the spot
## it already sits on (F during a pick-up) starts unloading at once.
func order_started(order: Order) -> void:
	var on_ground: bool = _phase == Phase.BOARD or _phase == Phase.DEPLOYED
	delivery_finished = false
	_stay = order != null and order.stay
	_phase = Phase.FLY
	unit.speed_boost = stats.capture_run_boost if order != null and order.rush else 1.0
	if order != null and order.kind in [Order.Kind.DELIVER, Order.Kind.PICKUP]:
		_land_point = _landing_point(order.target_position)
		if on_ground and order.kind == Order.Kind.DELIVER and _flat_distance(_land_point) <= stats.land_arrive_radius:
			_start_unloading()
			return
	if not unit.landing.holds_craft():
		unit.movement.altitude_override = NAN


## Where a delivery to `order` sets down: its target, moved onto walkable ground.
func landing_point() -> Vector3:
	return _land_point


## One decision of a delivery: fly to the landing point, descend, unload one unit at a time, lift off. A deploy
## (`Order.stay`) stays set down after unloading, taking boarders, until `use_ability` packs it up. Returns the flat
## velocity wanted; `delivery_finished` says when the order is done, and a plain delivery's way home is queued by then.
func deliver(nav: UnitNavigator, delta: float) -> Vector3:
	match _phase:
		Phase.FLY:
			return _fly_to_land(nav, delta)
		Phase.DESCEND:
			if _touched_down():
				_start_unloading()
		Phase.UNLOAD:
			_timer -= delta
			if _timer <= 0.0:
				if unit.cargo.entries.is_empty():
					_phase = Phase.DEPLOYED if _stay else Phase.LIFT
					_timer = 0.0 if _stay else stats.liftoff_delay
					_deploy_squads()
				else:
					_unload_one()
					_timer = stats.unload_interval
		Phase.DEPLOYED:
			_timer -= delta
			if _timer <= 0.0 and _board_one():
				_timer = stats.board_interval
		Phase.LIFT:
			if _lifted(delta):
				delivery_finished = true
				if _stay:
					flying_again.emit(unit)
				else:
					_go_home()
	return Vector3.ZERO


## One decision of a pick-up: descend where it is, take aboard the units that reach it one at a time, and once full,
## lift off. `delivery_finished` says when it is back up; it then hovers with its cargo.
func pick_up(nav: UnitNavigator, delta: float) -> Vector3:
	match _phase:
		Phase.FLY:
			return _fly_to_land(nav, delta)
		Phase.DESCEND:
			if _touched_down():
				_phase = Phase.BOARD
				_timer = 0.0
		Phase.BOARD:
			_timer -= delta
			if _timer <= 0.0 and _board_one():
				_timer = stats.board_interval
				if _full():
					_phase = Phase.LIFT
					_timer = stats.liftoff_delay
		Phase.LIFT:
			delivery_finished = _lifted(delta)
			if delivery_finished:
				flying_again.emit(unit)
	return Vector3.ZERO


func _fly_to_land(nav: UnitNavigator, delta: float) -> Vector3:
	if not nav.arrived:
		return nav.wanted_velocity(delta)
	_phase = Phase.DESCEND
	unit.speed_boost = 1.0 # The rush ends on arrival.
	unit.movement.altitude_override = _ground_at(_land_point) + stats.landed_clearance
	return Vector3.ZERO


func _touched_down() -> bool:
	return absf(unit.global_position.y - unit.movement.altitude_override) < 0.5


func _start_unloading() -> void:
	_phase = Phase.UNLOAD
	_timer = 0.0
	_unloaded = 0
	_unload_total = unit.cargo.entries.size()


## Waits on the ground, then climbs. True once it is back at cruise height.
func _lifted(delta: float) -> bool:
	if not is_nan(unit.movement.altitude_override):
		_timer -= delta
		if _timer <= 0.0:
			unit.movement.altitude_override = NAN
		return false
	return unit.global_position.y >= unit.movement.altitude_for(_ground_at(unit.global_position)) - 1.0


## Takes the first unit that is here to board and fits. True if one came aboard.
func _board_one() -> bool:
	unit.registry.units_near(unit.global_position, unit.stats.radius + stats.board_reach + 8.0, _near)
	for other: Unit in _near:
		if other.alive and _is_boarding_this(other) and can_board(other) \
				and _flat_distance(other.global_position) <= boarding_reach(other):
			_take_aboard(other)
			return true
	return false


## The unit leaves the map and rides on as data (same id, health and squad).
func _take_aboard(other: Unit) -> void:
	var entry := CargoEntry.new(other.id, other.stats, other.health.current)
	entry.squad_id = other.squad_id
	unit.cargo.load_entry(entry)
	if squads == null:
		squads = unit.get_tree().get_first_node_in_group(&"squads") as SquadRegistry
	if squads != null:
		squads.detach(other)
	other.stow()


## No room for even the smallest unit, or none of the units still on their way fits.
func _full() -> bool:
	if unit.cargo.free_room() < SMALLEST_SIZE - Cargo.EPSILON:
		return true
	var waiting: bool = false
	for other: Unit in unit.registry.all_units():
		if other.alive and _is_boarding_this(other):
			if can_board(other):
				return false
			waiting = true
	return waiting


func _is_boarding_this(other: Unit) -> bool:
	var order: Order = other.orders.current()
	return order != null and order.kind == Order.Kind.BOARD and order.target_unit_id == unit.id


func _flat_distance(to: Vector3) -> float:
	return Vector2(to.x - unit.global_position.x, to.z - unit.global_position.z).length()


## The way back: a land order for the nearest mothership pad with room, flagged so the state reads `RETURNING`. Queued
## waypoints are flown first.
func _go_home() -> void:
	var field: Airfield = Airfield.nearest_for(unit)
	if field == null:
		return
	var order: Order = Order.land(unit.team, PackedInt32Array([unit.id]), field.airfield_id)
	order.target_position = field.global_position
	order.returning = true
	unit.orders.append(order)


func _unload_one() -> void:
	var entry: CargoEntry = unit.cargo.take_first()
	var map: MapGrid = unit.registry.map
	var angle: float = unit.global_rotation.y + TAU * (float(_unloaded) + 0.5) / float(maxi(_unload_total, 1))
	_unloaded += 1
	var reach: float = unit.stats.radius + entry.unit_type.radius + stats.unload_gap
	var at: Vector3 = unit.global_position + Vector3(sin(angle), 0.0, cos(angle)) * reach
	if map != null and map.is_built():
		var cell: Vector2i = map.nearest_walkable(map.cell_of(at))
		if cell.x >= 0:
			at = map.cell_center(cell)
		at.y = map.surface_height(at)
	var landed: Unit = entry.land(unit.registry, unit.team, at)
	if squads != null and entry.squad_id != 0:
		squads.attach(entry.squad_id, landed, entry.supply)
		_deployed_squads[entry.squad_id] = true


func _deploy_squads() -> void:
	if squads != null:
		for squad_id: int in _deployed_squads:
			if not unit.cargo.entries.any(func(entry: CargoEntry) -> bool: return entry.squad_id == squad_id and not entry.supply):
				squads.mark_deployed(squad_id, unit.id)
	_deployed_squads.clear()


func _landing_point(point: Vector3) -> Vector3:
	var map: MapGrid = unit.registry.map
	if map == null or not map.is_built():
		return point
	var cell: Vector2i = map.nearest_walkable(map.cell_of(point), 48)
	return map.cell_center(cell) if cell.x >= 0 else point


func _ground_at(point: Vector3) -> float:
	var map: MapGrid = unit.registry.map
	return map.ground_height(point) if map != null else 0.0


## Side gunners: the first `side_gunners` infantry aboard with a weapon each shoot the nearest ground enemy in range.
## A hold without them (an empty carryall) has no guns. Nothing fires on the pad.
func _fire_gunners(delta: float) -> void:
	if unit.landing.holds_craft() or stats.side_gunners <= 0 or unit.registry == null or unit.registry.shots == null:
		return
	var manned: int = 0
	for entry: CargoEntry in unit.cargo.entries:
		var weapon: WeaponStats = entry.unit_type.weapon
		if entry.unit_type.cargo_class != UnitStats.CargoClass.INFANTRY or weapon == null:
			continue
		manned += 1
		if manned > stats.side_gunners:
			break
		var wait: float = maxf(float(_cooldowns.get(entry, 0.0)) - delta, 0.0)
		if wait <= 0.0:
			var target: Unit = _ground_enemy_within(weapon.max_range)
			if target != null:
				unit.registry.shots.fire(unit, target, weapon)
				wait = weapon.cooldown
		_cooldowns[entry] = wait
	if manned == 0:
		_cooldowns.clear()


## The nearest living enemy on the ground within `reach` (flat, edge to edge) that the carryall knows of, or null.
## Flyers are never chosen.
func _ground_enemy_within(reach: float) -> Unit:
	unit.registry.units_near(unit.global_position, reach + 8.0, _near)
	var best: Unit = null
	var best_distance: float = INF
	for other: Unit in _near:
		if not other.alive or other.team == unit.team or other.is_flying():
			continue
		var distance: float = Vector2(other.global_position.x - unit.global_position.x,
			other.global_position.z - unit.global_position.z).length()
		if distance <= reach + other.stats.radius and distance < best_distance and unit.knows(other) \
				and not unit.registry.is_shielded(unit.center(), other.center()):
			best = other
			best_distance = distance
	return best
