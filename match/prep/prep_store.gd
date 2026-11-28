class_name PrepStore
extends RefCounted
## What the preparation phase remembers between matches, per player: the last opening played on each level, and the
## squads saved for reuse. Data that doesn't read back is dropped.

## A test points this elsewhere, to leave the player's own file alone.
static var path: String = "user://preparation.cfg"

const LAST: String = "last_plan"
const SQUADS: String = "squads"
const SQUADS_KEY: String = "saved"


## The last opening played on `level_key`, or null.
static func last_plan(level_key: String) -> OpeningPlan:
	var file: ConfigFile = _read()
	var data: Variant = file.get_value(LAST, level_key) if file.has_section_key(LAST, level_key) else null
	return OpeningPlan.from_dict(data) if data is Dictionary else null


static func save_last_plan(level_key: String, plan: OpeningPlan) -> void:
	var file: ConfigFile = _read()
	file.set_value(LAST, level_key, plan.to_dict())
	_write(file)


## The saved squads, as `OpeningPlan.Group`s.
static func saved_squads() -> Array[OpeningPlan.Group]:
	var out: Array[OpeningPlan.Group] = []
	var rows: Variant = _read().get_value(SQUADS, SQUADS_KEY, [])
	if rows is Array:
		for row: Variant in rows:
			var group: OpeningPlan.Group = OpeningPlan.group_from_dict(row) if row is Dictionary else null
			if group != null:
				out.append(group)
	return out


## Saves a squad, replacing one of the same name.
static func save_squad(spec: SquadSpec, supplied: bool) -> void:
	var group := OpeningPlan.Group.new()
	group.spec = spec
	group.supplied = supplied
	var groups: Array[OpeningPlan.Group] = saved_squads().filter(
			func(each: OpeningPlan.Group) -> bool: return each.spec.display_name != spec.display_name)
	groups.append(group)
	_write_squads(groups)


static func delete_squad(squad_name: String) -> void:
	_write_squads(saved_squads().filter(
			func(each: OpeningPlan.Group) -> bool: return each.spec.display_name != squad_name))


static func _write_squads(groups: Array) -> void:
	var file: ConfigFile = _read()
	file.set_value(SQUADS, SQUADS_KEY, groups.map(
			func(group: OpeningPlan.Group) -> Dictionary: return group.to_dict()))
	_write(file)


static func _read() -> ConfigFile:
	var file := ConfigFile.new()
	if FileAccess.file_exists(path):
		file.load(path)
	return file


static func _write(file: ConfigFile) -> void:
	var error: Error = file.save(path)
	if error != OK:
		push_warning("Preparation not saved: %s" % error_string(error))
