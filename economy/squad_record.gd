class_name SquadRecord
extends RefCounted
## One squad or squadron in the match as data: its id, team, name, job, members and what they are fighting. Built squads wait aboard the mothership as
## `CargoEntry` data in a carryall's hold, added one by one as the units finish building; the carryall puts them
## down (`Carryall`), and from then on `unit_ids` lists the live members.

var id: int = 0
var team: int = 0
var display_name: String = ""
var job: SquadSpec.Job = SquadSpec.Job.ASSAULT
## True while the squad waits aboard as data.
var aboard: bool = true
## The carryalls it was built into that still hold some of it (unit ids); empty once deployed. A big squad takes
## several.
var carrier_ids: PackedInt32Array = PackedInt32Array()
## The unit type ids it has at full strength: what guard supply makes good (`GuardSupply`).
var roster: PackedStringArray = PackedStringArray()
## Guard supply replaces its losses while it guards a held point.
var supplied: bool = true
## Replacements built for it that are still riding to it (they keep it alive).
var supply: int = 0
var entries: Array[CargoEntry] = []
var unit_ids: PackedInt32Array = PackedInt32Array()
## A group of flyers (a squadron); otherwise a squad of ground units.
var squadron: bool = false
## A production line is still adding aircraft to it.
var building: bool = false
## Members riding in a hold since they left the map: the squad lasts while any are left.
var held: int = 0
## The member a player flies at the head of the squadron's V (set by `PilotSeats`), 0 for none.
var led_id: int = 0
## Holds `squad_engage_memory`; set by the `SquadRegistry`.
var stats: OrderStats

## Enemy unit id to the physics frame a member last fought it.
var _engaged: Dictionary = {}
## The one enemy a squadron is on together.
var _focus_id: int = 0


## Takes one of `type_id` off the full strength (a unit that left for another squad).
func strike_off(type_id: StringName) -> void:
	var at: int = roster.find(String(type_id))
	if at >= 0:
		roster.remove_at(at)


## "SQUAD 3", "SQUADRON 4".
func tag() -> String:
	return ("SQUADRON %d" if squadron else "SQUAD %d") % id


func short_tag() -> String:
	return ("SQN %d" if squadron else "SQD %d") % id


## A member is fighting the unit `target_id` (or was hit by it).
func report_engaged(target_id: int) -> void:
	_engaged[target_id] = Engine.get_physics_frames()


## The one of those a squadron takes together: it stays on its pick until it is gone or the whole squadron stops
## fighting (a plane between passes doesn't change it). 0 for none.
func focus_id(registry: UnitRegistry) -> int:
	var ids: Array = engaged_ids()
	if ids.is_empty() or registry.get_unit(_focus_id) == null:
		_focus_id = ids[0] if not ids.is_empty() else 0
	return _focus_id


## The units members fought within the last `squad_engage_memory` seconds.
func engaged_ids() -> Array:
	if _engaged.is_empty():
		return []
	var seconds: float = stats.squad_engage_memory if stats != null else 0.0
	var oldest: int = Engine.get_physics_frames() - ceili(seconds * Engine.physics_ticks_per_second)
	for id: int in _engaged.keys():
		if int(_engaged[id]) < oldest:
			_engaged.erase(id)
	return _engaged.keys()
