class_name OrderBrain
extends UnitBrain
## Drives the unit by its orders (OrderQueue), using its navigator, targeting and weapon. Behaviour by order:
## - Move: goes there; fires at enemies in range that happen to be ahead (in the fire arc), never turns or stops for
##   them.
## - Attack: chases its target until in range, faces it and fires; done when the target is gone or its team loses it.
## - Attack-move: goes there, but fights anything it meets on the way (enemies within `sight_range`), chasing at most
##   `leash_distance` from where it met them, so it can't be kited away; then carries on.
## - An Explorer that is deploying, deployed or packing up holds still (`Explorer`).
## - Land (fighters, VTOLs, carryalls): flies to a pad and lands to repair (`Landing`); done once repaired. A craft on
##   a pad stays there, orders or none, until another order, which waits for it to take off.
## - Deliver (carryalls): the carryall flies, lands, unloads and lifts off (`Carryall.deliver`).
## - Pick up (carryalls): it lands, takes units aboard until full and lifts off (`Carryall.pick_up`).
## - Board: walks to a carryall on a pick-up, which takes it aboard; it stops if the carryall lifts off or leaves.
## - Escort: keeps with its ward (a squadron in its V round it, others within `escort_distance`), fights known
##   enemies within `escort_leash` of the ward and comes back to it (`EscortDuty`). Done when the ward dies or lands
##   on a mothership pad. A plane circles a ward that stands.
## - Fixed wings can't stand: whenever one of the above has it fight, it makes attack passes (`AttackRun`).
## - Idle (no orders): holds its ground, faces and fires at enemies in range, the one that hit it last first. In a
##   squad or squadron it also goes to help a member that is fighting, then goes back (`SquadSupport`).
## - Squadrons fly in a V (`SquadronWing`): members on one order follow its first, and take the same target; idle
##   ones gather on a leader instead of going back to where they were. Behind a member a player flies they only
##   hold the V.
## - On an operation's move or attack-move, a squad's ground units keep to its slowest speed (`Order.pace`).
## Stop clears the queue, which makes the unit idle. Simulation.

var _unit: Unit
var _queue: OrderQueue
var _nav: UnitNavigator
var _targeting: UnitTargeting
var _weapon: Weapon
var _registry: UnitRegistry
var _active: Order
var _facing := Vector3.ZERO
## Attack-move: the enemy being fought, where the fight began, and an enemy given up on (leash).
var _engaged_id: int = 0
var _engaged: Unit:
	get:
		return _registry.get_unit(_engaged_id) if _engaged_id != 0 else null
	set(value):
		_engaged_id = value.id if value else 0
var _engaged_from := Vector3.ZERO
var _given_up_id: int = 0
## It was the squadron's target when given up on, so that doesn't bring it back.
var _gave_up_focus: bool = false
## A fixed wing's passes over what it fights.
var _attack_run := AttackRun.new()
## Idle in a squad: helping a member, and the way back afterwards.
var _support := SquadSupport.new()
var _going_back: bool = false
var _wing := SquadronWing.new()
var _escort := EscortDuty.new()
var _queue_clears: int = 0


func setup(unit: Unit, queue: OrderQueue, navigator: UnitNavigator, targeting: UnitTargeting, weapon: Weapon,
		registry: UnitRegistry) -> void:
	_unit = unit
	_queue = queue
	_nav = navigator
	_targeting = targeting
	_weapon = weapon
	_registry = registry


func wanted_facing() -> Vector3:
	return _facing


func wanted_velocity(delta: float) -> Vector3:
	_facing = Vector3.ZERO
	if _unit.explorer != null and _unit.explorer.anchored():
		_nav.stop()
		_active = null # Orders given meanwhile start afresh once it flies again.
		return Vector3.ZERO # Deploying, deployed or packing up: it holds still (an order packs it up first).
	var order: Order = _queue.current()
	while order and order.kind == Order.Kind.STOP:
		_queue.finish()
		order = _queue.current()
	var landing: Landing = _unit.landing
	# A squadron member whose leader a player is flying leaves its pad to join it.
	var called: bool = order == null and _wing.flown_leader(_unit) != null
	if landing != null and landing.must_leave(order, called):
		_weapon.target = null
		_nav.stop()
		_active = null # The order starts afresh once it is off the pad.
		return Vector3.ZERO
	if order != _active or _queue.clears != _queue_clears:
		_start(order)
	if order == null:
		if landing != null and landing.is_down():
			_weapon.target = null
			_facing = landing.pad_facing()
			return Vector3.ZERO
		return _idle(delta)
	match order.kind:
		Order.Kind.MOVE:
			var head: Unit = _head(order)
			if head != null:
				return _keep_station(head, order.formation_id)
			return _lead(_move(delta), order.formation_id)
		Order.Kind.ATTACK:
			var target: Unit = _registry.get_unit(order.target_unit_id)
			if target == null or not _unit.can_attack(target) or not _unit.team_knows(target):
				return _finish() # Gone, or the team lost it: the commander's order ends with the contact.
			# A squadron closes in its V, and breaks to fight once near.
			var near: float = _weapon.reach_to(target) + _squadron_break()
			if _unit.global_position.distance_to(target.global_position) > near:
				var ahead: Unit = _head(order)
				if ahead != null:
					_weapon.target = target
					return _keep_station(ahead, order.formation_id)
				return _lead(_fight(target, delta), order.formation_id)
			return _fight(target, delta)
		Order.Kind.ATTACK_MOVE:
			return _attack_move(order, delta)
		Order.Kind.LAND:
			return _land(delta)
		Order.Kind.DELIVER:
			var carryall: Carryall = _unit.carryall
			if carryall == null:
				return _finish()
			var velocity: Vector3 = carryall.deliver(_nav, delta)
			return _finish() if carryall.delivery_finished else velocity
		Order.Kind.PICKUP:
			var waiting: Carryall = _unit.carryall
			if waiting == null:
				return _finish()
			var velocity: Vector3 = waiting.pick_up(_nav, delta)
			return _finish() if waiting.delivery_finished else velocity
		Order.Kind.BOARD:
			return _board(order, delta)
		Order.Kind.ESCORT:
			return _escort_ward(order, delta)
	return _finish()


func _start(order: Order) -> void:
	_active = order
	_queue_clears = _queue.clears
	_support.reset()
	_going_back = false
	_engaged = null
	_given_up_id = 0
	_weapon.target = null
	if _unit.carryall != null:
		_unit.carryall.order_started(order)
	if order != null and order.kind == Order.Kind.ESCORT:
		_escort.reset(_unit)
	if order == null:
		_nav.stop()
	elif order.kind in [Order.Kind.DELIVER, Order.Kind.PICKUP]:
		_nav.go_to(_unit.carryall.landing_point(), _unit.carryall.stats.land_arrive_radius)
	elif order.kind == Order.Kind.MOVE or order.kind == Order.Kind.ATTACK_MOVE:
		_nav.go_to(order.target_position, _unit.stats.arrive_distance)
	else:
		_nav.stop()


func _move(delta: float) -> Vector3:
	_weapon.target = _targeting.in_range # Fires only if it happens to be ahead.
	_travel(_nav.goal, _unit.stats.arrive_distance)
	var velocity: Vector3 = _nav.wanted_velocity(delta)
	if _nav.arrived:
		return _finish()
	if _active.pace > 0.0:
		return velocity.limit_length(_active.pace) # With its squad, at the slowest one's speed.
	return velocity


func _board(order: Order, delta: float) -> Vector3:
	var ride: Unit = _registry.get_unit(order.target_unit_id)
	if ride == null or ride.carryall == null or not ride.carryall.accepting():
		_nav.stop()
		return _finish()
	_weapon.target = _targeting.in_range
	# Stop a little inside the reach; the carryall takes it from there.
	_nav.follow(ride.ground_point(), ride.carryall.boarding_reach(_unit) - ride.carryall.stats.board_reach * 0.5)
	return _nav.wanted_velocity(delta)


## Escort: fights what threatens the ward, else keeps with it, firing at what happens to be in range.
func _escort_ward(order: Order, delta: float) -> Vector3:
	var ward: Unit = _registry.get_unit(order.target_unit_id)
	if _escort.over(ward):
		return _finish()
	var threat: Unit = _escort.threat(_unit, _weapon, ward, delta)
	if threat != null:
		return _fight(threat, delta)
	_weapon.target = null
	var wing: FlightAutopilot = _unit.movement.autopilot
	var ward_wing: FlightAutopilot = ward.movement.autopilot
	if wing != null and ward.is_flying() and (ward_wing != null or ward.movement.flight != null):
		_nav.stop()
		var ward_speed: float = (ward.movement.flight.model.velocity if ward.movement.flight != null else ward_wing.velocity).length()
		_travel(ward.global_position, _unit.stats.escort_distance) # Far behind: back on its wings.
		if ward_speed > _unit.stats.speed:
			wing.request_jet() # A hover type keeps up with a faster ward on its wings.
		if wing.is_plane() and ward_speed < SquadronWing.MOVING_SPEED:
			_weapon.target = _targeting.in_range
			wing.orbit(ward.global_position) # It can't stand by a ward that stands: it circles it.
			return Vector3.ZERO
		if order.formation_id != 0 and _unit.squad != null:
			return _keep_station(ward, order.formation_id) # The squadron's V, with the ward at its point.
	_weapon.target = _targeting.in_range
	var at: Vector3 = ward.global_position if _unit.is_flying() else ward.ground_point()
	var reach: float = _unit.stats.radius + ward.stats.radius + _unit.stats.escort_distance
	_travel(at, reach)
	_nav.follow(at, reach)
	return _nav.wanted_velocity(delta)


## Heading for a pad it fires at what happens to be ahead, as on a move; over the pad it doesn't fire.
func _land(delta: float) -> Vector3:
	var landing: Landing = _unit.landing
	if landing == null:
		return _finish()
	var velocity: Vector3 = landing.fly(_active, _nav, delta)
	if landing.finished:
		return _finish()
	_weapon.target = _targeting.in_range if landing.is_flying_in() else null
	_facing = landing.pad_facing()
	return velocity


func _attack_move(order: Order, delta: float) -> Vector3:
	var engaged: Unit = _engaged
	if _engaged_id != 0 and (engaged == null or _leashed(engaged) or not _unit.team_knows(engaged)):
		if engaged and not _weapon.in_range(engaged):
			_given_up_id = _engaged_id # Leash: don't chase this one again unless it comes into range.
			_gave_up_focus = _unit.squad != null and _engaged_id == _unit.squad.focus_id(_registry)
		_engaged_id = 0
		_nav.go_to(order.target_position, _unit.stats.arrive_distance)
	var focus: Unit = _squadron_focus()
	if focus != null and _engaged != null and focus != _engaged:
		_engaged = focus # The squadron takes one target together.
		_engaged_from = _unit.global_position
	if _engaged == null:
		var found: Unit = focus if focus != null else _targeting.in_range
		if found == null and _targeting.in_sight and _targeting.in_sight.id != _given_up_id:
			found = _targeting.in_sight
		if found and _weapon.has_weapon():
			_engaged = found
			_engaged_from = _unit.global_position
	if _engaged:
		return _fight(_engaged, delta)
	var head: Unit = _head(order)
	if head != null:
		return _keep_station(head, order.formation_id)
	return _lead(_move(delta), order.formation_id)


## Whether the fight has gone too far from where it began. A fixed wing's passes swing wide, and a type with jet mode
## coasts a long way as it brakes, so for them the enemy's distance counts, not their own.
func _leashed(engaged: Unit) -> bool:
	var wing: FlightAutopilot = _unit.movement.autopilot
	var wide: bool = wing != null and (wing.is_plane() or wing.has_jet())
	var at: Vector3 = engaged.global_position if wide else _unit.global_position
	var from_start := Vector2(at.x - _engaged_from.x, at.z - _engaged_from.z)
	var leash: float = _unit.stats.leash_distance
	if _unit.is_flying() and _unit.squad != null and engaged.id == _unit.squad.focus_id(_registry):
		leash = maxf(leash, _unit.squad.stats.squadron_focus_reach)
	return from_start.length() > leash


## Chase `target` into range, then stand, face it and let the weapon fire.
func _fight(target: Unit, delta: float) -> Vector3:
	_weapon.target = target
	var to_target: Vector3 = target.global_position - _unit.global_position
	if not _weapon.has_weapon():
		_nav.follow(target.global_position, _unit.stats.radius + target.stats.radius + 1.0)
		return _nav.wanted_velocity(delta)
	var wing: FlightAutopilot = _unit.movement.autopilot
	if wing != null and wing.is_plane():
		_nav.stop() # It can't stand and fire: it makes attack passes.
		return _attack_run.velocity(wing, _unit, target)
	if _weapon.in_range(target):
		_nav.stop()
		_facing = to_target
		return Vector3.ZERO
	var reach: float = _weapon.reach_to(target) * 0.9
	if _weapon.is_shielded(target):
		reach = _unit.stats.radius + target.stats.radius + 1.0 # Closes in until it is through the shell.
	_travel(target.global_position, reach)
	_nav.follow(target.global_position, reach)
	return _nav.wanted_velocity(delta)


## No orders: holds its ground, unless its squad is fighting something it can go and help with. What it can already
## hit comes first while its squad's target is out of range (a fixed wing keeps to the pass it is flying).
func _idle(delta: float) -> Vector3:
	var flown: Unit = _wing.flown_leader(_unit)
	if flown != null and _wing.leader(_unit, 0) == flown:
		return _rejoin(flown) # Behind a player they stay in the V, whatever the squadron is fighting.
	var shared: Unit = _support.target(_unit, _weapon, _registry)
	var wing: FlightAutopilot = _unit.movement.autopilot
	var in_hand: Unit = _targeting.in_range
	if shared != null and (in_hand == null or _weapon.in_range(shared) or (wing != null and wing.is_plane())):
		_going_back = false
		return _fight(shared, delta)
	var head: Unit = _wing.leader(_unit, 0)
	if head != null:
		return _rejoin(head)
	var velocity: Vector3 = _alone(in_hand, delta)
	return _lead(velocity, 0)


## Idle behind a squadron leader: it re-forms on it rather than going back to where it was.
func _rejoin(head: Unit) -> Vector3:
	_support.reset()
	_going_back = false
	_nav.stop()
	return _keep_station(head, 0)


## Idle and not following anyone: holds its ground, or goes back to the post it left to help.
func _alone(in_hand: Unit, delta: float) -> Vector3:
	if in_hand != null or not _support.post.is_finite():
		if _support.post.is_finite():
			_nav.stop()
			_going_back = false
		return _hold_ground()
	if not _going_back:
		_going_back = true
		_nav.go_to(_support.post, _unit.stats.arrive_distance)
	_weapon.target = null
	var velocity: Vector3 = _nav.wanted_velocity(delta)
	if _nav.arrived:
		_support.reset()
		_going_back = false
		_nav.stop()
		return Vector3.ZERO
	return velocity


## The squadron leader to follow on this order, or null (none for an order given to this unit alone).
func _head(order: Order) -> Unit:
	return _wing.leader(_unit, order.formation_id) if order.formation_id != 0 else null


func _keep_station(head: Unit, formation_id: int) -> Vector3:
	if _weapon.target == null or formation_id == 0:
		_weapon.target = _targeting.in_range # Fires at what happens to be ahead.
	var velocity: Vector3 = _wing.follow(_unit, head, formation_id)
	_facing = _wing.facing
	return velocity


## A squadron's leader holds back for the rest (anything else flies as it likes).
func _lead(velocity: Vector3, formation_id: int) -> Vector3:
	return _wing.lead(_unit, velocity, formation_id)


## How far beyond weapon reach a squadron attacking something breaks its V.
func _squadron_break() -> float:
	return _unit.squad.stats.squadron_break_distance if _unit.squad != null else 0.0


## The enemy an attack-moving squadron member should take: the one its squadron is on, if it can and it is within
## `squadron_focus_reach` beyond notice or weapon range.
func _squadron_focus() -> Unit:
	if _unit.squad == null or not _unit.is_flying():
		return null
	var target: Unit = _registry.get_unit(_unit.squad.focus_id(_registry))
	if target == null or (target.id == _given_up_id and _gave_up_focus) or not _unit.can_attack(target) or not _unit.knows(target):
		return null
	var distance: float = _unit.global_position.distance_to(target.global_position)
	var reach: float = maxf(_unit.stats.sight_range, _weapon.reach_to(target)) + _unit.squad.stats.squadron_focus_reach
	return target if distance <= reach else null


## A type with jet mode flies a long way on its wings.
func _travel(point: Vector3, stop_distance: float) -> void:
	if _unit.movement.autopilot != null:
		_unit.movement.autopilot.travel(point, stop_distance)


func _hold_ground() -> Vector3:
	var target: Unit = _targeting.in_range
	_weapon.target = target
	if target:
		_facing = target.global_position - _unit.global_position
	return Vector3.ZERO


func _finish() -> Vector3:
	_queue.finish()
	return Vector3.ZERO
