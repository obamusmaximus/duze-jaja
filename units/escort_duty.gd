class_name EscortDuty
extends RefCounted
## An escort order's judgement (`docs/mechanics/orders.md`, "Escort"): whether the escort is over (the escorted unit,
## the ward, is gone or has landed on a mothership pad after flying), and which threat to fight: the known enemy
## nearest the ward within `UnitStats.escort_leash`, given up once it is farther than the leash plus weapon reach from
## the ward. Searches every `scan_interval`, staggered by unit id. Used by `OrderBrain`, which flies or walks the
## escort. Simulation.

var _threat_id: int = 0
var _timer: float = 0.0
## The ward was seen off a pad, so landing on one ends the escort (a carryall escorted from its pad doesn't end it).
var _ward_flew: bool = false
var _found: Array[Unit] = []


func reset(unit: Unit) -> void:
	_threat_id = 0
	_ward_flew = false
	_timer = fposmod(float(unit.id) * 0.618034, 1.0) * unit.stats.scan_interval


## The escort is done: `ward` is gone, or back down on a mothership pad.
func over(ward: Unit) -> bool:
	if ward == null or not ward.alive:
		return true
	var pad: Landing = ward.landing
	var down: bool = pad != null and pad.is_down()
	if not down:
		_ward_flew = true
		return false
	return _ward_flew and pad.airfield() is DeckAirfield


## The enemy to fight for `ward`, or null to stay with it.
func threat(unit: Unit, weapon: Weapon, ward: Unit, delta: float) -> Unit:
	if not weapon.has_weapon():
		return null
	var held: Unit = unit.registry.get_unit(_threat_id) if _threat_id != 0 else null
	if held != null and not _keeps(unit, weapon, ward, held):
		held = null
		_threat_id = 0
		_timer = 0.0 # Look again at once.
	_timer -= delta
	if held != null or _timer > 0.0:
		return held
	_timer = unit.stats.scan_interval
	unit.registry.units_near(ward.global_position, unit.stats.escort_leash, _found)
	var nearest: float = INF
	for other: Unit in _found:
		if not other.alive or not unit.can_attack(other) or not unit.knows(other):
			continue
		var distance: float = _flat(ward, other)
		if distance < nearest:
			nearest = distance
			held = other
	_found.clear()
	_threat_id = held.id if held != null else 0
	return held


func _keeps(unit: Unit, weapon: Weapon, ward: Unit, threat_unit: Unit) -> bool:
	return threat_unit.alive and unit.can_attack(threat_unit) and unit.team_knows(threat_unit) \
			and _flat(ward, threat_unit) <= unit.stats.escort_leash + weapon.reach_to(threat_unit)


static func _flat(a: Unit, b: Unit) -> float:
	return Vector2(a.global_position.x - b.global_position.x, a.global_position.z - b.global_position.z).length()
