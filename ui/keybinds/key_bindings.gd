class_name KeyBindings
extends RefCounted
## The player's key bindings. The Input Map is what the game reads; this changes it, keeps the changes in
## `user://keybinds.cfg` and names inputs for the screen. Only actions that differ from the project's defaults are
## saved, so a new default in `project.godot` reaches everyone who never changed that action. A binding is one key
## or mouse button, without modifiers (modifier keys can be bound on their own).

## Bindings one action can hold.
const SLOTS: int = 3
const SECTION: String = "bindings"
const NONE_TEXT: String = "—"

## Where the changes are saved. Tests point it elsewhere.
static var path: String = "user://keybinds.cfg"


## Puts the defaults back, then the saved changes on top. Anything unreadable keeps its default.
static func load_and_apply() -> void:
	for action: StringName in KeyCatalog.actions():
		_apply(action, defaults(action))
	var config := ConfigFile.new()
	if config.load(path) != OK or not config.has_section(SECTION):
		return
	for key: String in config.get_section_keys(SECTION):
		var action := StringName(key)
		var stored: Variant = config.get_value(SECTION, key)
		if not KeyCatalog.has(action) or KeyCatalog.is_rule(action, KeyCatalog.LOCKED) or not stored is Array:
			continue
		var events: Array[InputEvent] = []
		for text: Variant in stored:
			var event: InputEvent = decode(str(text))
			if event != null and refusal(action, event) == "" and events.size() < SLOTS:
				events.append(event)
		var broken: bool = events.is_empty() and not (stored as Array).is_empty()
		if broken or (events.is_empty() and KeyCatalog.is_rule(action, KeyCatalog.REQUIRED)):
			continue
		_apply(action, events)


static func save() -> void:
	var config := ConfigFile.new()
	for action: StringName in KeyCatalog.actions():
		if is_changed(action):
			var stored: Array[String] = []
			for event: InputEvent in events_of(action):
				stored.append(encode(event))
			config.set_value(SECTION, action, stored)
	var error: Error = config.save(path)
	if error != OK:
		push_warning("Key bindings not saved to %s: %s" % [path, error_string(error)])


static func events_of(action: StringName) -> Array[InputEvent]:
	var found: Array[InputEvent] = []
	if InputMap.has_action(action):
		found.assign(InputMap.action_get_events(action))
	return found


## The project's own bindings (`project.godot`).
static func defaults(action: StringName) -> Array[InputEvent]:
	var found: Array[InputEvent] = []
	var setting: Variant = ProjectSettings.get_setting("input/%s" % action)
	if setting is Dictionary:
		found.assign((setting as Dictionary).get("events", []))
	return found


static func is_changed(action: StringName) -> bool:
	var now: Array[InputEvent] = events_of(action)
	var was: Array[InputEvent] = defaults(action)
	if now.size() != was.size():
		return true
	for i: int in now.size():
		if encode(now[i]) != encode(was[i]):
			return true
	return false


## Puts `event` in `slot` of `action` (past the end adds it). The same input in another slot moves here.
static func assign(action: StringName, slot: int, event: InputEvent) -> void:
	var events: Array[InputEvent] = events_of(action)
	var at: int = mini(slot, events.size())
	if at == events.size():
		events.append(event)
	else:
		events[at] = event
	for i: int in range(events.size() - 1, -1, -1):
		if i != at and same_input(events[i], event):
			events.remove_at(i)
	_apply(action, events.slice(0, SLOTS))


## Empties `slot`. Returns false when the action must keep that binding.
static func clear(action: StringName, slot: int) -> bool:
	var events: Array[InputEvent] = events_of(action)
	if slot >= events.size():
		return true
	if events.size() == 1 and KeyCatalog.is_rule(action, KeyCatalog.REQUIRED):
		return false
	events.remove_at(slot)
	_apply(action, events)
	return true


## Takes `event` off `action`, wherever it is.
static func unbind(action: StringName, event: InputEvent) -> void:
	var events: Array[InputEvent] = events_of(action)
	for i: int in range(events.size() - 1, -1, -1):
		if same_input(events[i], event):
			events.remove_at(i)
	_apply(action, events)


static func reset(action: StringName) -> void:
	_apply(action, defaults(action))


static func reset_all() -> void:
	for action: StringName in KeyCatalog.actions():
		reset(action)


## The other actions that would fire on `event` at the same time as `action`.
static func conflicts(action: StringName, event: InputEvent) -> Array[StringName]:
	var found: Array[StringName] = []
	for other: StringName in KeyCatalog.actions():
		if not KeyCatalog.clash(action, other):
			continue
		for bound: InputEvent in events_of(other):
			if same_input(bound, event):
				found.append(other)
				break
	return found


## Why `taker` can't have `event` taken from `owner` for it, or "" if it can.
static func keeps(owner: StringName, event: InputEvent) -> String:
	if KeyCatalog.is_rule(owner, KeyCatalog.LOCKED):
		return "%s is reserved for %s" % [event_text(event), KeyCatalog.label(owner)]
	if KeyCatalog.is_rule(owner, KeyCatalog.REQUIRED):
		for bound: InputEvent in events_of(owner):
			if not same_input(bound, event):
				return ""
		return "%s needs %s. Give it another binding first" % [KeyCatalog.label(owner), event_text(event)]
	return ""


## Why `action` can't use this kind of input, or "" if it can.
static func refusal(action: StringName, event: InputEvent) -> String:
	var button := event as InputEventMouseButton
	if KeyCatalog.is_rule(action, KeyCatalog.MOUSE_ONLY) and button == null:
		return "%s needs a mouse button" % KeyCatalog.label(action)
	if button != null and _is_wheel(button.button_index):
		if KeyCatalog.is_rule(action, KeyCatalog.HELD | KeyCatalog.MOUSE_ONLY):
			return "%s can't use the wheel" % KeyCatalog.label(action)
	return ""


## A clean binding for a pressed key or mouse button, or null for anything else.
static func from_input(event: InputEvent) -> InputEvent:
	if not event.is_pressed() or event.is_echo():
		return null
	var key := event as InputEventKey
	if key != null:
		if key.physical_keycode != KEY_NONE:
			return _key(key.physical_keycode, true)
		return _key(key.keycode, false) if key.keycode != KEY_NONE else null
	var button := event as InputEventMouseButton
	return _mouse(button.button_index) if button != null else null


static func same_input(a: InputEvent, b: InputEvent) -> bool:
	if a is InputEventMouseButton and b is InputEventMouseButton:
		return (a as InputEventMouseButton).button_index == (b as InputEventMouseButton).button_index
	var one := a as InputEventKey
	var two := b as InputEventKey
	if one == null or two == null:
		return false
	if one.physical_keycode != KEY_NONE and two.physical_keycode != KEY_NONE:
		return one.physical_keycode == two.physical_keycode
	return _layout_key(one) == _layout_key(two)


## "key:p:<code>" (a place on the keyboard), "key:l:<code>" (a character) or "mouse:<button>"; "" for other events.
static func encode(event: InputEvent) -> String:
	var key := event as InputEventKey
	if key != null:
		if key.physical_keycode != KEY_NONE:
			return "key:p:%d" % key.physical_keycode
		return "key:l:%d" % key.keycode
	var button := event as InputEventMouseButton
	return "mouse:%d" % button.button_index if button != null else ""


static func decode(text: String) -> InputEvent:
	var parts: PackedStringArray = text.split(":")
	var code: int = parts[-1].to_int()
	if code <= 0:
		return null
	if parts.size() == 2 and parts[0] == "mouse":
		return _mouse(code as MouseButton)
	if parts.size() == 3 and parts[0] == "key" and parts[1] in ["p", "l"]:
		return _key(code as Key, parts[1] == "p")
	return null


## What the screen calls an input, in upper case. Keys are named as the player's keyboard layout prints them.
static func event_text(event: InputEvent) -> String:
	var button := event as InputEventMouseButton
	if button != null:
		match button.button_index:
			MOUSE_BUTTON_LEFT: return "LMB"
			MOUSE_BUTTON_RIGHT: return "RMB"
			MOUSE_BUTTON_MIDDLE: return "MMB"
			MOUSE_BUTTON_WHEEL_UP: return "WHEEL UP"
			MOUSE_BUTTON_WHEEL_DOWN: return "WHEEL DOWN"
			MOUSE_BUTTON_WHEEL_LEFT: return "WHEEL LEFT"
			MOUSE_BUTTON_WHEEL_RIGHT: return "WHEEL RIGHT"
			MOUSE_BUTTON_XBUTTON1: return "MOUSE 4"
			MOUSE_BUTTON_XBUTTON2: return "MOUSE 5"
		return "MOUSE %d" % button.button_index
	var key := event as InputEventKey
	if key == null:
		return event.as_text().to_upper()
	var code: Key = _layout_key(key)
	var mac: bool = OS.get_name() == "macOS"
	match code:
		KEY_ESCAPE: return "ESC"
		KEY_META: return "CMD" if mac else "META"
		KEY_ALT: return "OPTION" if mac else "ALT"
		KEY_PAGEUP: return "PAGE UP"
		KEY_PAGEDOWN: return "PAGE DOWN"
	if code > 32 and code < 127:
		return String.chr(code).to_upper()
	return OS.get_keycode_string(code).to_upper()


## The first binding of `action`, for a prompt on screen ("F  BOOST").
static func short_text(action: StringName) -> String:
	var events: Array[InputEvent] = events_of(action)
	return event_text(events[0]) if not events.is_empty() else NONE_TEXT


static func _apply(action: StringName, events: Array[InputEvent]) -> void:
	if not InputMap.has_action(action):
		return
	Input.action_release(action) # A held input that stops being bound would stay down.
	InputMap.action_erase_events(action)
	for event: InputEvent in events:
		InputMap.action_add_event(action, event)


## The character or key this binding is on the current layout.
static func _layout_key(key: InputEventKey) -> Key:
	if key.physical_keycode == KEY_NONE:
		return key.keycode
	if DisplayServer.get_name() == "headless":
		return key.physical_keycode
	var code: Key = DisplayServer.keyboard_get_keycode_from_physical(key.physical_keycode)
	return code if code != KEY_NONE else key.physical_keycode


static func _is_wheel(button: MouseButton) -> bool:
	return button >= MOUSE_BUTTON_WHEEL_UP and button <= MOUSE_BUTTON_WHEEL_RIGHT


static func _key(code: Key, physical: bool) -> InputEventKey:
	var event := InputEventKey.new()
	event.device = -1 # Every device.
	if physical:
		event.physical_keycode = code
	else:
		event.keycode = code
	return event


static func _mouse(button: MouseButton) -> InputEventMouseButton:
	var event := InputEventMouseButton.new()
	event.device = -1
	event.button_index = button
	return event
