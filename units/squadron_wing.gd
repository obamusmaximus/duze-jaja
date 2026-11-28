class_name SquadronWing
extends RefCounted
## A squadron's V (`docs/mechanics/units.md`, "Squadrons"): who leads this unit, where its place behind the leader is
## and how to fly there, and how a leader holds back for the rest. Members on the same order (`Order.formation_id`)
## fly together; idle ones gather on the first idle member near them. The leader is the first free member in the
## record's order, so the next one leads when it dies, lands or is flown. A member a player flies as the squadron's
## leader (`SquadRecord.led_id`) is followed by every idle member, however far, in its own height and at its own pace.
## Used by `OrderBrain`. Simulation.

## Below this speed a leader counts as standing: followers keep their places by its facing.
const MOVING_SPEED: float = 2.0
## A hovering follower within this of its place behind a standing leader stays put (metres).
const PLACE_SLACK: float = 1.0

## Where a hovering follower should face; zero while it flies on.
var facing := Vector3.ZERO


## The member of `picked` to fly when a player takes a selected squadron: the first of it in the record's order that
## `seats` allows, one in the air before one on a pad. Null unless they are two or more of one squadron.
static func to_fly(picked: Array[Unit], seats: PilotSeats) -> Unit:
	if picked.size() < 2 or picked[0].squad == null or not picked[0].squad.squadron:
		return null
	for unit: Unit in picked:
		if unit.squad != picked[0].squad:
			return null
	var parked: Unit = null
	for id: int in picked[0].squad.unit_ids:
		for unit: Unit in picked:
			if unit.id != id or not seats.can_inhabit(unit):
				continue
			if unit.landing == null or not unit.landing.holds_craft():
				return unit
			if parked == null:
				parked = unit
	return parked


## The member of `unit`'s squadron that a player is flying at its head, or null (also while it is on the autopilot).
func flown_leader(unit: Unit) -> Unit:
	if unit.squad == null or unit.squad.led_id == 0 or unit.squad.led_id == unit.id:
		return null
	var head: Unit = unit.registry.get_unit(unit.squad.led_id)
	return head if head != null and head.squad == unit.squad and head.movement.flight != null else null


## The unit `unit` follows on the order group `formation_id` (0: while idle), or null if it leads or flies alone.
func leader(unit: Unit, formation_id: int) -> Unit:
	if not _free(unit):
		return null
	if formation_id == 0:
		var flown: Unit = flown_leader(unit)
		if flown != null and unit.orders.current() == null:
			return flown
	for id: int in unit.squad.unit_ids:
		if id == unit.id:
			return null
		var other: Unit = unit.registry.get_unit(id)
		if other != null and _together(unit, other, formation_id):
			return other
	return null


## The velocity that takes `unit` to its place behind `head`.
func follow(unit: Unit, head: Unit, formation_id: int) -> Vector3:
	facing = Vector3.ZERO
	var stats: OrderStats = unit.squad.stats
	var wing: FlightAutopilot = unit.movement.autopilot
	var piloted: PilotFlight = head.movement.flight
	var lead_velocity: Vector3 = piloted.model.velocity if piloted != null else head.movement.autopilot.velocity
	var on_wings: bool = not piloted.hovering() if piloted != null else head.movement.autopilot.is_fixed_wing()
	var motion := Vector3(lead_velocity.x, 0.0, lead_velocity.z)
	var speed: float = motion.length()
	var moving: bool = speed > MOVING_SPEED
	var nose: Vector3 = -head.global_basis.z
	# A player's hover strafes and backs up: its V stays behind its nose.
	var heading: Vector3 = motion.normalized() if moving and (piloted == null or on_wings) else nose
	var offset: Vector3 = Formation.v_offset(_place(unit, head, formation_id), heading,
			stats.squadron_back, stats.squadron_side)
	var to: Vector3 = head.global_position + offset - unit.global_position
	to.y = 0.0
	# Too slow behind a player for a plane to stay with: it circles them until they speed up.
	var too_slow: bool = false
	if piloted != null:
		var slowest: float = unit.stats.flight_min_speed * stats.squadron_slow_share
		too_slow = speed < slowest
		wing.station(head.global_position.y, lead_velocity.y, speed, stats.squadron_wingman_overspeed,
				stats.squadron_slow_share)
		if too_slow and wing.is_plane():
			wing.orbit(head.global_position)
			return Vector3.ZERO
	else:
		wing.keep_above(head.global_position.y)
	if on_wings and not too_slow:
		wing.request_jet()
	elif piloted != null:
		wing.travel(unit.global_position + to, 0.0) # A VTOL left far behind flies back on its wings.
	if wing.is_fixed_wing():
		if to.length() > stats.squadron_steer_distance * 3.0:
			return wing.approach(unit.global_position + to) # Far off: straight there, flat out.
		# Aim well ahead of the place and bend toward it sideways; make up distance along with speed.
		var along: float = to.dot(heading)
		var aim: Vector3 = heading * stats.squadron_steer_distance + to - heading * along
		var pace: float = clampf(speed + along * stats.squadron_catch_up, 1.0, wing.speed_limit())
		return aim.normalized() * pace
	var velocity: Vector3 = motion + to * stats.squadron_catch_up
	if not moving and to.length() <= PLACE_SLACK:
		facing = heading
		return Vector3.ZERO
	return velocity.limit_length(wing.speed_limit())


## A leader's `velocity`, held to what every follower can fly, less a margin for them to catch up. With planes behind
## it, its idle orbit also widens and speeds up so the inside of the V can keep up.
func lead(unit: Unit, velocity: Vector3, formation_id: int) -> Vector3:
	if not _free(unit):
		return velocity
	var stats: OrderStats = unit.squad.stats
	var wing: FlightAutopilot = unit.movement.autopilot
	var cruise: float = wing.travel_speed()
	var slowest_hover: float = wing.top_speed()
	var followers: int = 0
	var forming: bool = false
	var heading: Vector3 = -unit.global_basis.z
	for id: int in unit.squad.unit_ids:
		var other: Unit = unit.registry.get_unit(id)
		if other != null and other != unit and _together(unit, other, formation_id):
			followers += 1
			wing.keep_above(other.movement.autopilot.own_cruise_height()) # As high as the one who needs it most.
			var place: Vector3 = unit.global_position + Formation.v_offset(followers, heading,
					stats.squadron_back, stats.squadron_side)
			var short := Vector2(place.x - other.global_position.x, place.z - other.global_position.z)
			forming = forming or short.length() > stats.squadron_steer_distance
			cruise = minf(cruise, other.movement.autopilot.travel_speed())
			slowest_hover = minf(slowest_hover, other.stats.speed)
	if followers == 0:
		return velocity
	if wing.is_plane():
		var rows: int = ceili(followers * 0.5)
		wing.lead_formation(rows * stats.squadron_side * 2.0, stats.squadron_orbit_pace)
	var cap: float = cruise if wing.is_fixed_wing() else minf(slowest_hover, cruise)
	return velocity.limit_length(cap * (stats.squadron_forming_share if forming else stats.squadron_cruise_share))


## Whether `unit` is in the air, in a squadron and free to fly in its V.
func _free(unit: Unit) -> bool:
	return unit.squad != null and unit.is_flying() and unit.movement.autopilot != null \
			and unit.movement.flight == null and (unit.landing == null or unit.landing.phase == Landing.Phase.NONE)


## Whether `other` flies with `unit` on this order group (0: both idle and within the rejoin distance).
func _together(unit: Unit, other: Unit, formation_id: int) -> bool:
	if not _free(other):
		return false
	var order: Order = other.orders.current()
	if formation_id != 0:
		return order != null and order.formation_id == formation_id
	if order != null:
		return false
	if flown_leader(unit) != null:
		return true # All idle members are in the player's V, near or far.
	var reach: float = unit.squad.stats.squadron_rejoin_distance
	var flat := Vector2(other.global_position.x - unit.global_position.x, other.global_position.z - unit.global_position.z)
	return flat.length_squared() <= reach * reach


## This follower's place in the V, from 1.
func _place(unit: Unit, head: Unit, formation_id: int) -> int:
	var place: int = 1
	for id: int in unit.squad.unit_ids:
		if id == unit.id:
			break
		var other: Unit = unit.registry.get_unit(id)
		if other != null and other != head and _together(unit, other, formation_id):
			place += 1
	return place
