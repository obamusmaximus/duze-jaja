class_name TuningCatalog
extends RefCounted
## Debug: what the tuning panel shows and how it names it. Tabs follow the parts of the game; each tab has sections
## (a heading and the stats classes under it), and each section one foldable entry per `.tres` of those classes in
## `res://tuning/`. A stats class lists its most-tuned settings in a `KEY` constant (`const KEY: Array[StringName]`;
## a class extending another stats class adds its own as `KEY_MORE`): they come first in its entries, highlighted.
## A new stats class needs a row in `TABS`.

const DIR: String = "res://tuning/"
## Tab title, then its sections: [heading, [stats classes]].
const TABS: Array[Array] = [
	["Units", [
		["Unit types", ["UnitStats"]],
		["Weapons", ["WeaponStats"]],
		["Damage against armor", ["DamageProfile"]],
		["Abilities", ["BoostStats", "DeployStats", "FlightModeStats", "OverclockStats"]],
		["Squad presets", ["SquadStats"]],
		["Holds", ["CargoStats"]],
		["Orders, squads and squadrons", ["OrderStats"]]]],
	["Air", [
		["Jet flight model", ["FlightStats"]],
		["Hover flight model", ["HoverStats"]],
		["Carryalls", ["CarryallStats"]],
		["Explorer", ["ExplorerStats"]],
		["Airfields", ["AirfieldStats"]],
		["Pads", ["PadStats"]]]],
	["First person", [
		["Cockpit", ["CockpitStats"]],
		["Helmet HUD", ["HelmetHudStats"]],
		["Commando jetpack", ["JetpackStats"]],
		["Seeker shotgun", ["SeekerShotgunStats"]],
		["Commando scanner", ["TrackingStats"]],
		["Commando HUD", ["JetHudStats"]]]],
	["Match", [
		["Match trial", ["MatchStats"]],
		["Economy", ["EconomyStats"]],
		["AI commander", ["AiStats"]],
		["Operations", ["OperationStats"]],
		["Capture points", ["CaptureStats"]],
		["Vision and scanner overlay", ["VisionStats"]]]],
	["Camera", [
		["Camera presets", ["CameraStats"]],
		["Bird's-eye view", ["BirdsEyeStats"]],
		["RTS controls", ["PlayerControlStats"]],
		["Strategy view controls", ["StrategyControlStats"]]]],
	["HUD", [
		["HUD, menus and UI scale", ["UiStats"]],
		["Operations map", ["OperationMapStats"]]]],
	["World", [
		["Battlefield", ["BattlefieldStats"]],
		["Motherships", ["MothershipStats"]],
		["Terrain", ["HeightmapStats"]],
		["Map grid and pathing", ["MapStats"]],
		["Sea", ["WaterStats"]],
		["Light presets", ["LightStats"]],
		["Materials", ["WorldLookStats"]],
		["Lamps", ["LampStats"]],
		["Combat effects", ["FxStats"]]]],
	["Audio", [
		["Mix", ["AudioStats"]],
		["Flight sound", ["FlightSoundStats"]],
		["Sound cues", ["SfxCue"]]]],
	["Debug", [
		["Test units", ["TestUnitStats"]],
		["Slow time", ["TimeScaleStats"]],
		["Playtest log", ["PlaytestLogStats"]]]],
]

## Stats class name to its resources, loaded once. Resources a scene already loaded come back as the same instance,
## so edits reach the running game.
var by_class: Dictionary = {}


func _init() -> void:
	for file: String in DirAccess.get_files_at(DIR):
		var clean: String = file.trim_suffix(".remap")
		if not clean.ends_with(".tres"):
			continue
		var resource: Resource = load(DIR + clean)
		var script: Script = resource.get_script() if resource != null else null
		if script == null:
			continue
		var stats_class: String = script.get_global_name()
		if not by_class.has(stats_class):
			by_class[stats_class] = []
		(by_class[stats_class] as Array).append(resource)


## The resources of a section's classes: the `_default` one first, then by name.
func resources_of(classes: Array) -> Array[Resource]:
	var out: Array[Resource] = []
	for stats_class: String in classes:
		for resource: Resource in by_class.get(stats_class, []):
			out.append(resource)
	out.sort_custom(func(a: Resource, b: Resource) -> bool:
		var a_default: bool = a.resource_path.ends_with("_default.tres")
		var b_default: bool = b.resource_path.ends_with("_default.tres")
		if a_default != b_default:
			return a_default
		return a.resource_path < b.resource_path)
	return out


## What an entry is called: its `display_name` if it has one, else its file name less what all of `siblings` share
## (`flight_vtol.tres` among the flight presets: VTOL).
static func entry_name(resource: Resource, siblings: Array[Resource]) -> String:
	var shown: Variant = resource.get(&"display_name")
	if shown is String and not (shown as String).is_empty():
		return (shown as String).to_upper()
	var base: String = resource.resource_path.get_file().get_basename()
	var prefix: String = base
	for other: Resource in siblings:
		var name: String = other.resource_path.get_file().get_basename()
		while not name.begins_with(prefix):
			prefix = prefix.left(prefix.length() - 1)
	prefix = prefix.left(prefix.rfind("_") + 1)
	return base.trim_prefix(prefix).replace("_", " ").to_upper()


## The class's (and its base classes') `KEY` settings, in order.
static func key_settings(resource: Resource) -> Array[StringName]:
	var out: Array[StringName] = []
	var script: Script = resource.get_script()
	while script != null:
		var constants: Dictionary = script.get_script_constant_map()
		for list_name: String in ["KEY_MORE", "KEY"]:
			if constants.get(list_name) is Array:
				for prop: Variant in constants[list_name]:
					if not out.has(StringName(prop)):
						out.append(StringName(prop))
		script = script.get_base_script()
	return out
