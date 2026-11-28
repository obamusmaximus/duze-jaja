class_name KeyCatalog
extends RefCounted
## What the controls menu lists: every player-facing action of the Input Map, once, in a section, with its label and
## the rules a rebind must keep. The keys themselves are the Input Map's. A new action gets a row here
## (`debug/ui_check/` fails if one is missing).

# Where an action is listening. Two actions may share a key only if these never overlap.
const RTS: int = 1
const JET: int = 2
const HOVER: int = 4
const COMMANDO: int = 8
## The terrain brush's own keys, which only work while it is on.
const BRUSH: int = 16
const PILOT: int = JET | HOVER | COMMANDO
const ALWAYS: int = RTS | PILOT | BRUSH

# Rules.
## Only a mouse button works (the script reads the click's position).
const MOUSE_ONLY: int = 1
## Held down, so a wheel notch can't drive it.
const HELD: int = 2
## Can't be changed.
const LOCKED: int = 4
## Can't be left without a binding.
const REQUIRED: int = 8

## Actions that are meant to share an input: a click and a drag of the same button.
const SHARED: Array = [[&"camera_drag", &"order_click"]]
## Input Map actions no script reads, so they get no row.
const UNLISTED: Array[StringName] = [&"deselect"]

## Sections in menu order. A row is [action, label, contexts, rules, note]; a row with an empty action is fixed
## reference text, [&"", label, 0, 0, note, shown keys]. `debug` sections show in debug builds only.
const SECTIONS: Array[Dictionary] = [
	{"name": "Camera", "rows": [
		[&"camera_pan_forward", "Pan forward", RTS, HELD],
		[&"camera_pan_back", "Pan back", RTS, HELD],
		[&"camera_pan_left", "Pan left", RTS, HELD],
		[&"camera_pan_right", "Pan right", RTS, HELD],
		[&"camera_drag", "Drag pan", RTS, MOUSE_ONLY | HELD],
		[&"camera_rotate", "Drag to rotate", RTS, HELD],
		[&"camera_rotate_left", "Rotate left", RTS, HELD],
		[&"camera_rotate_right", "Rotate right", RTS, HELD],
		[&"camera_zoom_in", "Zoom in", RTS, 0],
		[&"camera_zoom_out", "Zoom out", RTS, 0],
		[&"camera_reset", "Reset the camera", RTS, 0],
		[&"toggle_strategy_view", "Bird's-eye view", RTS, 0],
		[&"", "Trackpad zoom", 0, 0, "", "SCROLL / PINCH"],
		[&"", "Trackpad rotate", 0, 0, "", "OPTION + SCROLL"],
	]},
	{"name": "Selection", "rows": [
		[&"select", "Select", RTS, MOUSE_ONLY | REQUIRED, "Drag for a box"],
		[&"select_add", "Add to the selection", RTS, HELD],
		[&"cycle_main_type", "Next main type", RTS, 0],
		[&"squad_select", "Select the whole squad", RTS, 0, "Squads and squadrons"],
		[&"control_group_set", "Set a control group", RTS, HELD, "Hold, then press a group"],
		[&"control_group_1", "Control group 1", RTS, 0],
		[&"control_group_2", "Control group 2", RTS, 0],
		[&"control_group_3", "Control group 3", RTS, 0],
		[&"control_group_4", "Control group 4", RTS, 0],
		[&"control_group_5", "Control group 5", RTS, 0],
		[&"control_group_6", "Control group 6", RTS, 0],
	]},
	{"name": "Orders", "rows": [
		[&"order_click", "Order", RTS, MOUSE_ONLY | REQUIRED, "Move, attack or land"],
		[&"order_attack_move", "Attack-move", RTS, 0],
		[&"order_stop", "Stop", RTS, 0],
		[&"squad_form", "Form a squad", RTS, 0, "Aircraft form a squadron"],
		[&"order_queue", "Queue orders", RTS, HELD],
		[&"order_seek_airfield", "Land at nearest airfield", RTS | JET | HOVER, 0, "Piloting: autopilot on or off"],
		[&"unit_ability", "Unit ability", RTS | PILOT, 0, "Main type, or the unit you pilot"],
	]},
	{"name": "Piloting", "rows": [
		[&"inhabit", "Pilot or leave", RTS | PILOT, 0, "A selected flyer, squadron or commando"],
		[&"", "Aim", 0, 0, "", "MOUSE"],
		[&"pilot_fire", "Fire", PILOT, HELD],
		[&"pilot_lock", "Lock target", JET | HOVER, 0],
		[&"free_look", "Free look", JET | HOVER, HELD],
		[&"pilot_pitch_up", "Pitch up / forward", PILOT, HELD, "Jet pitches, hover and commando move"],
		[&"pilot_pitch_down", "Pitch down / back", PILOT, HELD],
		[&"pilot_roll_left", "Roll / strafe left", PILOT, HELD],
		[&"pilot_roll_right", "Roll / strafe right", PILOT, HELD],
		[&"pilot_up", "Up / jump", HOVER | COMMANDO, HELD],
		[&"pilot_down", "Down", HOVER, HELD],
		[&"air_brake", "Air brake", JET, HELD],
		[&"pilot_jet", "Commando jet", COMMANDO, HELD, "Tap to hover, hold and move to surge"],
	]},
	{"name": "General", "rows": [
		[&"show_keybinds", "Controls menu", ALWAYS, REQUIRED],
		[&"pause", "Pause / back", ALWAYS, LOCKED],
	]},
	{"name": "Debug", "debug": true, "rows": [
		[&"debug_time_slower", "Slower time", ALWAYS, 0],
		[&"debug_time_faster", "Faster time", ALWAYS, 0],
		[&"debug_time_reset", "Normal time", ALWAYS, 0],
		[&"save_playtest_log", "Save a playtest log", ALWAYS, 0],
		[&"debug_show_map_grid", "Map grid and paths", ALWAYS, 0],
		[&"debug_show_vision", "Vision overlay", ALWAYS, 0],
		[&"debug_show_ai", "AI commander overlay", ALWAYS, 0],
		[&"debug_day_night", "Day / night", ALWAYS, 0],
	]},
	{"name": "Terrain edit mode", "debug": true, "rows": [
		[&"debug_heightmap_reload", "Re-import heightmap", ALWAYS, 0],
		[&"debug_heightmap_save", "Save heightmap", ALWAYS, 0],
		[&"debug_reference_layer", "Write Krita reference", ALWAYS, 0],
		[&"debug_height_bands", "Height bands", ALWAYS, 0],
		[&"debug_brush_toggle", "Terrain brush on / off", ALWAYS, 0],
		[&"debug_brush_mode", "Brush mode", BRUSH, 0],
		[&"debug_brush_smaller", "Brush smaller", BRUSH, 0],
		[&"debug_brush_larger", "Brush larger", BRUSH, 0],
	]},
]

## Action to its row, built on first use.
static var _rows: Dictionary = {}


static func actions() -> Array[StringName]:
	var found: Array[StringName] = []
	found.assign(_index().keys())
	return found


static func has(action: StringName) -> bool:
	return _index().has(action)


static func label(action: StringName) -> String:
	return _index()[action][1] if has(action) else String(action)


static func contexts(action: StringName) -> int:
	return _index()[action][2] if has(action) else 0


static func is_rule(action: StringName, rule: int) -> bool:
	return has(action) and (_index()[action][3] as int) & rule != 0


## Whether `a` and `b` would clash on the same input.
static func clash(a: StringName, b: StringName) -> bool:
	if a == b or contexts(a) & contexts(b) == 0:
		return false
	for pair: Array in SHARED:
		if a in pair and b in pair:
			return false
	return true


static func _index() -> Dictionary:
	if _rows.is_empty():
		for section: Dictionary in SECTIONS:
			for row: Array in section["rows"]:
				if row[0] != &"":
					_rows[row[0]] = row
	return _rows
