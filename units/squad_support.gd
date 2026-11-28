class_name SquadSupport
extends RefCounted
## Shared engagement (`docs/mechanics/units.md`, "Squads"): picks the enemy an idle unit goes to fight because a
## member of its squad or squadron is fighting it, and remembers the post it left, to go back to. It joins only what
## it can reach within `leash_distance` of that post. A squadron's members all take its one focus target when they can
## (`SquadRecord.focus_id`, from `squadron_focus_reach` away). Used by `OrderBrain`. Simulation.

## Where the unit stood when it left to help; `Vector3.INF` while it hasn't left.
var post: Vector3 = Vector3.INF

var _target_id: int = 0


func reset() -> void:
	post = Vector3.INF
	_target_id = 0


## The enemy to go and fight, or null. It keeps its pick while it can; a new one is the nearest the squad is fighting.
func target(unit: Unit, weapon: Weapon, registry: UnitRegistry) -> Unit:
	if unit.squad != null and unit.is_flying() and weapon.has_weapon():
		var focus: Unit = registry.get_unit(unit.squad.focus_id(registry))
		if focus != null and unit.can_attack(focus) and _reaches(unit, weapon, focus, unit.squad.stats.squadron_focus_reach) \
				and unit.knows(focus):
			_target_id = focus.id
			if not post.is_finite():
				post = unit.global_position
			return focus
	var current: Unit = registry.get_unit(_target_id) if _target_id != 0 else null
	if current != null and unit.squad != null and unit.team_knows(current) and _reaches(unit, weapon, current):
		return current
	_target_id = 0
	if unit.squad == null or not weapon.has_weapon():
		return null
	var best: Unit = null
	var nearest: float = INF
	for id: int in unit.squad.engaged_ids():
		var other: Unit = registry.get_unit(id)
		if other == null or not unit.can_attack(other):
			continue
		var distance: float = unit.global_position.distance_squared_to(other.global_position)
		if distance < nearest and _reaches(unit, weapon, other) and unit.knows(other):
			nearest = distance
			best = other
	if best != null:
		_target_id = best.id
		if not post.is_finite():
			post = unit.global_position
	return best


func _reaches(unit: Unit, weapon: Weapon, other: Unit, at_least: float = 0.0) -> bool:
	var from: Vector3 = post if post.is_finite() else unit.global_position
	var flat := Vector2(other.global_position.x - from.x, other.global_position.z - from.z)
	return flat.length() <= maxf(unit.stats.leash_distance, at_least) + weapon.reach_to(other)
