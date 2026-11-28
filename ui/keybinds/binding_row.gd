class_name BindingRow
extends PanelContainer
## One line of the controls menu: an action's label and note, a key cap per binding slot and a reset button that
## shows once the action differs from its default. It only reports what was pressed; `refresh` re-reads the Input Map.

signal slot_pressed(action: StringName, slot: int)
signal clear_pressed(action: StringName, slot: int)
signal reset_pressed(action: StringName)

var action: StringName

var _caps: Array[Button] = []
var _reset := Button.new()
var _locked: bool = false
var _listening_slot: int = -1


## `data` is a `KeyCatalog` row.
func _init(data: Array, stats: UiStats) -> void:
	action = data[0]
	_locked = action == &"" or KeyCatalog.is_rule(action, KeyCatalog.LOCKED)
	theme_type_variation = &"PanelInset"
	var line := HBoxContainer.new()
	line.add_theme_constant_override(&"separation", UiTokens.px(1))
	add_child(line)
	var names := VBoxContainer.new()
	names.add_theme_constant_override(&"separation", 0)
	names.custom_minimum_size.x = UiTokens.px(stats.keybind_name_units)
	names.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	names.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	line.add_child(names)
	names.add_child(_text((data[1] as String).to_upper(), &"LabelCaptionLight"))
	if data.size() > 4 and data[4] != "":
		names.add_child(_text((data[4] as String).to_upper(), &"LabelNote"))
	var slot_width: int = UiTokens.px(stats.keybind_slot_units)
	for slot: int in KeyBindings.SLOTS:
		if _locked:
			line.add_child(_fixed(data, slot, slot_width))
			continue
		var cap := Button.new()
		cap.custom_minimum_size.x = slot_width
		cap.clip_text = true
		cap.focus_mode = Control.FOCUS_NONE
		cap.pressed.connect(func() -> void: slot_pressed.emit(action, slot))
		cap.gui_input.connect(_on_cap_input.bind(slot))
		_caps.append(cap)
		line.add_child(cap)
	_reset.text = "RESET"
	_reset.focus_mode = Control.FOCUS_NONE
	_reset.custom_minimum_size.x = UiTokens.px(stats.keybind_reset_units)
	_reset.pressed.connect(func() -> void: reset_pressed.emit(action))
	line.add_child(_reset)
	refresh()


## The slot waiting for an input (-1: none).
func set_listening(slot: int) -> void:
	_listening_slot = slot
	refresh()


func refresh() -> void:
	var changed: bool = not _locked and KeyBindings.is_changed(action)
	# Kept in the layout while hidden, so the columns don't move.
	_reset.modulate.a = 1.0 if changed else 0.0
	_reset.disabled = not changed
	_reset.mouse_filter = Control.MOUSE_FILTER_STOP if changed else Control.MOUSE_FILTER_IGNORE
	if _locked:
		return
	var events: Array[InputEvent] = KeyBindings.events_of(action)
	for slot: int in _caps.size():
		var cap: Button = _caps[slot]
		var bound: bool = slot < events.size()
		# The next free slot is offered; the ones after it stay blank.
		var offered: bool = slot <= events.size()
		cap.disabled = false
		cap.modulate.a = 1.0 if offered else 0.0
		cap.mouse_filter = Control.MOUSE_FILTER_STOP if offered else Control.MOUSE_FILTER_IGNORE
		cap.tooltip_text = ""
		if slot == _listening_slot:
			cap.theme_type_variation = &"KeyCapListening"
			cap.text = "PRESS..."
			continue
		if not bound:
			cap.theme_type_variation = &"KeyCapEmpty"
			cap.text = "+"
			continue
		var clashes: Array[StringName] = KeyBindings.conflicts(action, events[slot])
		cap.theme_type_variation = &"KeyCap" if clashes.is_empty() else &"KeyCapClash"
		cap.text = KeyBindings.event_text(events[slot])
		if not clashes.is_empty():
			var others: PackedStringArray = []
			for other: StringName in clashes:
				others.append(KeyCatalog.label(other))
			cap.tooltip_text = "Also used by %s" % ", ".join(others)


func _on_cap_input(event: InputEvent, slot: int) -> void:
	var button := event as InputEventMouseButton
	if button != null and button.pressed and button.button_index == MOUSE_BUTTON_RIGHT:
		_caps[slot].accept_event()
		clear_pressed.emit(action, slot)


## A cell that can't be pressed: reference text, or a locked action's keys.
func _fixed(data: Array, slot: int, width: int) -> Control:
	var shown: String = ""
	if action == &"":
		shown = data[5] if slot == 0 else ""
	else:
		var events: Array[InputEvent] = KeyBindings.events_of(action)
		shown = KeyBindings.event_text(events[slot]) if slot < events.size() else ""
	var cell := PanelContainer.new()
	cell.theme_type_variation = &"Tag" if shown != "" else &"PanelClear"
	cell.custom_minimum_size.x = width
	var text: Label = _text(shown, &"LabelMuted")
	text.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	text.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	cell.add_child(text)
	return cell


static func _text(words: String, variation: StringName) -> Label:
	var label := Label.new()
	label.theme_type_variation = variation
	label.text = words
	label.clip_text = true
	return label
