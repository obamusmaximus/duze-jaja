class_name SquadRegistry
extends Node
## The match's squads and squadrons: gives each an id (unique, never reused), keeps them by team and finds the one a
## unit belongs to (`Unit.squad_id`, `Unit.squad`); a unit is in at most one. Members stay selectable one by one: a
## squad is a command group, not a selection group. They are made by production, or from units in the field (`form`).
## Simulation. Group `squads`.

signal squad_added(squad: SquadRecord)
signal squad_removed(squad: SquadRecord)
## Units in the field were put into new squads (views re-read membership).
signal formed

## Set by the level; each record reads `squad_engage_memory` from it.
var stats: OrderStats

var _next_id: int = 1
var _by_id: Dictionary = {}


func _ready() -> void:
	add_to_group(&"squads")


## Registers a squad (aboard, no units yet: the production line adds each one as it is built) and returns it.
func create(team: int, spec: SquadSpec) -> SquadRecord:
	var squad := SquadRecord.new()
	squad.id = _next_id
	_next_id += 1
	squad.team = team
	squad.display_name = spec.display_name
	squad.job = spec.job
	_add(squad)
	return squad


## Registers a squadron a production line is building: empty until the line attaches each aircraft, and kept even
## with no members until `finish_building`.
func create_squadron(team: int, spec: SquadSpec) -> SquadRecord:
	var squad := SquadRecord.new()
	squad.id = _next_id
	_next_id += 1
	squad.team = team
	squad.display_name = spec.display_name
	squad.job = spec.job
	squad.squadron = true
	squad.aboard = false
	squad.building = true
	_add(squad)
	return squad


## No more aircraft are coming (built, or cancelled).
func finish_building(squad: SquadRecord) -> void:
	squad.building = false
	_disband_if_empty(squad)


## Whether a unit can be in a squad or squadron: carryalls and Explorers can't.
static func can_join(unit: Unit) -> bool:
	return unit.carryall == null and unit.explorer == null


## Makes `units` (one team's) a squad of the ground units and a squadron of the aircraft, taking each out of the one it
## was in. Units that are already exactly a squad keep it. Returns the squads they are now in.
func form(units: Array[Unit]) -> Array[SquadRecord]:
	var ground: Array[Unit] = []
	var air: Array[Unit] = []
	for unit: Unit in units:
		if unit.alive and can_join(unit):
			(air if unit.is_flying() else ground).append(unit)
	var out: Array[SquadRecord] = []
	var made: bool = false
	for group: Array[Unit] in [ground, air]:
		if group.is_empty():
			continue
		var squad: SquadRecord = _squad_of_exactly(group)
		if squad == null:
			squad = SquadRecord.new()
			squad.id = _next_id
			_next_id += 1
			squad.team = group[0].team
			squad.squadron = group == air
			squad.aboard = false
			squad.display_name = squad.tag()
			_add(squad)
			if squad.squadron:
				# The member list is the order of command: fixed wings first, as they can't wait for a leader.
				var planes: Array[Unit] = group.filter(_is_plane)
				group = planes + group.filter(func(unit: Unit) -> bool: return not _is_plane(unit))
			for unit: Unit in group:
				_leave(unit)
				_join(squad, unit)
				squad.roster.append(String(UnitCatalog.id_of(unit.stats)))
			made = true
		out.append(squad)
	if made:
		formed.emit()
	return out


static func _is_plane(unit: Unit) -> bool:
	return unit.stats.flight_style == UnitStats.FlightStyle.FIXED_WING


func get_squad(id: int) -> SquadRecord:
	return _by_id.get(id)


## Every squad and squadron of `team`, aboard or deployed, by id.
func of_team(team: int) -> Array[SquadRecord]:
	var out: Array[SquadRecord] = []
	for squad: SquadRecord in _by_id.values():
		if squad.team == team:
			out.append(squad)
	out.sort_custom(func(a: SquadRecord, b: SquadRecord) -> bool: return a.id < b.id)
	return out


func aboard_of(team: int) -> Array[SquadRecord]:
	var out: Array[SquadRecord] = []
	for squad: SquadRecord in _by_id.values():
		if squad.team == team and squad.aboard:
			out.append(squad)
	return out


## Drops a squad that has nothing left (its carryall was lost, or it was scrapped).
func disband(squad: SquadRecord) -> void:
	if _by_id.erase(squad.id):
		squad_removed.emit(squad)


## A deployed squad's unit joins it (carryalls call this as they unload); `replacement` for one sent by guard supply.
func attach(squad_id: int, unit: Unit, replacement: bool = false) -> void:
	var squad: SquadRecord = get_squad(squad_id)
	if squad == null or unit.team != squad.team:
		return
	if replacement:
		squad.supply = maxi(squad.supply - 1, 0)
	else:
		squad.held = maxi(squad.held - 1, 0)
	_join(squad, unit)


## A unit going aboard a hold leaves the squad's units on the map; the squad stays, and `attach` takes it back.
func detach(unit: Unit) -> void:
	var squad: SquadRecord = get_squad(unit.squad_id)
	if squad == null:
		return
	var at: int = squad.unit_ids.find(unit.id)
	if at >= 0:
		squad.unit_ids.remove_at(at)
		squad.held += 1


## A member (or with `replacement`, a supply unit on its way) was lost in a hold: its carryall went down.
func lose_held(squad_id: int, replacement: bool = false) -> void:
	var squad: SquadRecord = get_squad(squad_id)
	if squad == null:
		return
	if replacement:
		squad.supply = maxi(squad.supply - 1, 0)
	else:
		squad.held = maxi(squad.held - 1, 0)
	_disband_if_empty(squad)


## The carryall `carrier_id` holds nothing of the squad any more (it unloaded it, or was lost). With no carryall left
## holding any of it, the squad is no longer aboard.
func mark_deployed(squad_id: int, carrier_id: int) -> void:
	var squad: SquadRecord = get_squad(squad_id)
	if squad == null:
		return
	var at: int = squad.carrier_ids.find(carrier_id)
	if at >= 0:
		squad.carrier_ids.remove_at(at)
	if squad.carrier_ids.is_empty():
		squad.aboard = false
	_disband_if_empty(squad)


## Drops the squad if nothing of it is left anywhere.
func disband_if_empty(squad: SquadRecord) -> void:
	_disband_if_empty(squad)


func _add(squad: SquadRecord) -> void:
	squad.stats = stats
	_by_id[squad.id] = squad
	squad_added.emit(squad)


func _join(squad: SquadRecord, unit: Unit) -> void:
	unit.squad_id = squad.id
	unit.squad = squad
	squad.unit_ids.append(unit.id)
	if not unit.died.is_connected(_on_member_died):
		unit.died.connect(_on_member_died)


## Takes a unit out of whatever squad it is in.
func _leave(unit: Unit) -> void:
	var squad: SquadRecord = get_squad(unit.squad_id)
	unit.squad_id = 0
	unit.squad = null
	if squad == null:
		return
	var at: int = squad.unit_ids.find(unit.id)
	if at >= 0:
		squad.unit_ids.remove_at(at)
		squad.strike_off(UnitCatalog.id_of(unit.stats)) # Not a loss: nothing to replace.
		_disband_if_empty(squad)


## The live squad whose members are exactly `units`, or null.
func _squad_of_exactly(units: Array[Unit]) -> SquadRecord:
	var squad: SquadRecord = get_squad(units[0].squad_id)
	if squad == null or squad.aboard or squad.held > 0 or squad.supply > 0 or squad.unit_ids.size() != units.size():
		return null
	for unit: Unit in units:
		if unit.squad_id != squad.id:
			return null
	return squad


func _disband_if_empty(squad: SquadRecord) -> void:
	if squad.unit_ids.is_empty() and not squad.aboard and not squad.building and squad.held == 0 and squad.supply == 0:
		disband(squad)


func _on_member_died(unit: Unit) -> void:
	var squad: SquadRecord = get_squad(unit.squad_id)
	if squad == null:
		return
	var at: int = squad.unit_ids.find(unit.id)
	if at >= 0:
		squad.unit_ids.remove_at(at)
	_disband_if_empty(squad)
