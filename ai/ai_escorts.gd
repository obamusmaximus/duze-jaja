class_name AiEscorts
extends RefCounted
## Notes in the AI commander's journal when a squadron on one of its goals starts escorting a carryall
## (`docs/mechanics/ai.md`): the operation runner gives the escort order while the goal's ground squads are carried
## (`docs/mechanics/operations.md`). Reads only its own team's units. Simulation.

## Squad id to the carryall id it was last seen escorting.
var _escorting: Dictionary = {}


func update(army: AiArmy, picture: AiPicture, world: AiWorld, journal: AiJournal) -> void:
	var seen: Dictionary = {}
	for goal: AiGoal in army.goals:
		if not goal.is_active():
			continue
		for squad_id: int in goal.squad_ids:
			var info: AiPicture.SquadInfo = picture.squads.get(squad_id)
			var squad: SquadRecord = world.squads.get_squad(squad_id)
			if info == null or squad == null or not info.squadron:
				continue
			var ward_id: int = _ward_of(squad, world)
			if ward_id == 0:
				continue
			seen[squad_id] = ward_id
			if int(_escorting.get(squad_id, 0)) == ward_id:
				continue
			var ward: Unit = world.registry.get_unit(ward_id)
			journal.add(picture.time, "escort", "ESCORT %s: squadron %s guards carryall %d to %s" % [goal.kind_name(),
					info.name, ward_id, goal.point_name], info.position, ward.global_position if ward != null else info.position)
	_escorting = seen


## The unit the squadron's members are escorting, or 0.
static func _ward_of(squad: SquadRecord, world: AiWorld) -> int:
	for unit: Unit in world.members(squad):
		var order: Order = unit.orders.current()
		if order != null and order.kind == Order.Kind.ESCORT:
			return order.target_unit_id
	return 0
