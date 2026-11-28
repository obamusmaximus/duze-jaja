extends CanvasLayer
## Autoload `KeybindPage`: the controls menu, over any level. `show_keybinds` (Tab) or the pause menu's Controls
## button opens it: sections down the left, the section's bindings on the right. Click a key cap and press an input
## to rebind it, right-click a cap to clear it. It pauses the game while open (which also frees the cursor) and
## leaves the pause as it found it. It also loads the saved bindings at launch. What it lists is `KeyCatalog`; the
## bindings are `KeyBindings`' (`docs/mechanics/ui.md`, "Controls menu").

signal closed

## Above the pause menu, under the loading screen.
const LAYER: int = 105
const UI_STATS_PATH: String = "res://tuning/ui_default.tres"
const HINT: String = "CLICK A KEY TO CHANGE IT · RIGHT CLICK CLEARS IT"

var _stats: UiStats = load(UI_STATS_PATH)
## Everything below is made on the first open (`_build`): a node made here and never added would leak.
var _root: Control
var _scroll: FitScroll
var _status: Label
var _replace: Button
var _cancel: Button
var _reset_all: Button
var _close: Button
## Section index to its rail button and its page of rows.
var _tabs: Array[Button] = []
var _pages: Array[VBoxContainer] = []
var _rows: Dictionary = {}
var _section: int = 0
var _was_paused: bool = false
## The slot waiting for an input.
var _listening: StringName = &""
var _slot: int = 0
## An input waiting for the player to agree to take it from other actions.
var _pending: InputEvent
var _confirm_reset: bool = false


func _ready() -> void:
	KeyBindings.load_and_apply()
	layer = LAYER
	process_mode = Node.PROCESS_MODE_ALWAYS


func is_open() -> bool:
	return _root != null and _root.visible


func open() -> void:
	if is_open():
		return
	if _root == null:
		_build()
	_was_paused = get_tree().paused
	get_tree().paused = true
	_root.visible = true
	_stop_editing()
	_show_section(_section)


func close() -> void:
	if not is_open():
		return
	_stop_editing()
	_root.visible = false
	get_tree().paused = _was_paused
	closed.emit()


func _input(event: InputEvent) -> void:
	if _listening != &"" and _pending == null:
		_capture(event)
		return
	if event.is_action_pressed(&"show_keybinds"):
		if is_open():
			close()
		else:
			open()
		get_viewport().set_input_as_handled()
	elif is_open() and event.is_action_pressed(&"pause"):
		get_viewport().set_input_as_handled()
		if _pending != null:
			_stop_editing()
		else:
			close()


## While a slot listens, every key and mouse button is its to take. Esc backs out.
func _capture(event: InputEvent) -> void:
	if not (event is InputEventKey or event is InputEventMouseButton):
		return
	get_viewport().set_input_as_handled()
	if event.is_action_pressed(&"pause"):
		_stop_editing()
		return
	var binding: InputEvent = KeyBindings.from_input(event)
	if binding == null:
		return
	var why: String = KeyBindings.refusal(_listening, binding)
	if why != "":
		_say(why, true)
		return
	var clashes: Array[StringName] = KeyBindings.conflicts(_listening, binding)
	if clashes.is_empty():
		_take(binding)
		return
	var names: PackedStringArray = []
	for other: StringName in clashes:
		why = KeyBindings.keeps(other, binding)
		if why != "":
			_say(why, true)
			return
		names.append(KeyCatalog.label(other))
	_pending = binding
	_say("%s is used by %s" % [KeyBindings.event_text(binding), ", ".join(names)], true)
	_replace.visible = true
	_cancel.visible = true


## Binds `binding` to the listening slot, taking it off whatever it clashes with.
func _take(binding: InputEvent) -> void:
	for other: StringName in KeyBindings.conflicts(_listening, binding):
		KeyBindings.unbind(other, binding)
	KeyBindings.assign(_listening, _slot, binding)
	KeyBindings.save()
	_stop_editing()


func _stop_editing() -> void:
	if _rows.has(_listening):
		(_rows[_listening] as BindingRow).set_listening(-1)
	_listening = &""
	_pending = null
	_confirm_reset = false
	_reset_all.text = "RESET ALL"
	_replace.visible = false
	_cancel.visible = false
	_say(HINT, false)
	_refresh()


func _on_slot_pressed(action: StringName, slot: int) -> void:
	_stop_editing()
	_listening = action
	# A new binding goes in the first free slot.
	_slot = mini(slot, KeyBindings.events_of(action).size())
	(_rows[action] as BindingRow).set_listening(_slot)
	_say("%s: press a key or mouse button · %s cancels" % [KeyCatalog.label(action),
			KeyBindings.short_text(&"pause")], false)


func _on_clear_pressed(action: StringName, slot: int) -> void:
	_stop_editing()
	if not KeyBindings.clear(action, slot):
		_say("%s needs at least one binding" % KeyCatalog.label(action), true)
		return
	KeyBindings.save()
	_refresh()


func _on_reset_pressed(action: StringName) -> void:
	_stop_editing()
	KeyBindings.reset(action)
	KeyBindings.save()
	_refresh()


## Asks once more before throwing away every change.
func _on_reset_all_pressed() -> void:
	if not _confirm_reset:
		_stop_editing()
		_confirm_reset = true
		_reset_all.text = "CONFIRM RESET"
		_say("Every binding goes back to its default", true)
		return
	KeyBindings.reset_all()
	KeyBindings.save()
	_stop_editing()


func _refresh() -> void:
	for row: BindingRow in _rows.values():
		row.refresh()
	_close.text = "CLOSE  %s" % KeyBindings.short_text(&"show_keybinds")


func _say(text: String, warning: bool) -> void:
	_status.text = text.to_upper()
	_status.theme_type_variation = &"LabelWarning" if warning else &"LabelMuted"


func _show_section(index: int) -> void:
	if _listening != &"":
		_stop_editing()
	_section = index
	for i: int in _pages.size():
		_pages[i].visible = i == index
		_tabs[i].set_pressed_no_signal(i == index)
	_scroll.scroll_vertical = 0


## Built the first time it opens: the theme and the Input Map are ready by then.
func _build() -> void:
	_root = Control.new()
	_scroll = FitScroll.new()
	_status = Label.new()
	_replace = Button.new()
	_cancel = Button.new()
	_reset_all = Button.new()
	_close = Button.new()
	_root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_root.visible = false
	add_child(_root)
	var dim := ColorRect.new()
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	dim.color = Color(UiTokens.BLACK, 0.7)
	_root.add_child(dim)
	var fit := ScreenFit.new()
	fit.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_root.add_child(fit)
	var card: VBoxContainer = _box(true, 0)
	fit.add_child(card)
	var header := PanelContainer.new()
	header.theme_type_variation = &"ModuleHeader"
	header.add_child(_label("CONTROLS", &"LabelHeadingDark"))
	card.add_child(header)
	var body := PanelContainer.new()
	body.theme_type_variation = &"PanelDeep"
	card.add_child(body)
	var content: VBoxContainer = _box(true, 2)
	body.add_child(content)
	var split: HBoxContainer = _box(false, 2)
	content.add_child(split)
	var rail: VBoxContainer = _box(true, 1)
	rail.custom_minimum_size.x = UiTokens.px(_stats.keybind_rail_units)
	split.add_child(rail)
	_scroll.preferred_units = _stats.keybind_list_units
	_scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	split.add_child(_scroll)
	var pages: VBoxContainer = _box(true, 0)
	pages.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_scroll.add_child(pages)
	for section: Dictionary in KeyCatalog.SECTIONS:
		if section.get("debug", false) and not OS.is_debug_build():
			continue
		_add_section(section, rail, pages)
	_status.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_status.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_status.clip_text = true
	var footer: HBoxContainer = _box(false, 1)
	footer.add_child(_status)
	for pair: Array in [[_replace, "REPLACE", func() -> void: _take(_pending)], [_cancel, "CANCEL", _stop_editing],
			[_reset_all, "RESET ALL", _on_reset_all_pressed], [_close, "CLOSE", close]]:
		var button: Button = pair[0]
		button.text = pair[1]
		button.focus_mode = Control.FOCUS_NONE
		button.pressed.connect(pair[2])
		footer.add_child(button)
	content.add_child(footer)


func _add_section(section: Dictionary, rail: VBoxContainer, pages: VBoxContainer) -> void:
	var index: int = _pages.size()
	var tab := Button.new()
	tab.text = (section["name"] as String).to_upper()
	tab.toggle_mode = true
	tab.focus_mode = Control.FOCUS_NONE
	tab.alignment = HORIZONTAL_ALIGNMENT_LEFT
	tab.pressed.connect(_show_section.bind(index))
	rail.add_child(tab)
	_tabs.append(tab)
	var page: VBoxContainer = _box(true, 1)
	pages.add_child(page)
	_pages.append(page)
	for data: Array in section["rows"]:
		var row := BindingRow.new(data, _stats)
		row.slot_pressed.connect(_on_slot_pressed)
		row.clear_pressed.connect(_on_clear_pressed)
		row.reset_pressed.connect(_on_reset_pressed)
		page.add_child(row)
		if row.action != &"":
			_rows[row.action] = row


static func _box(vertical: bool, gap_units: int) -> BoxContainer:
	var box: BoxContainer = VBoxContainer.new() if vertical else HBoxContainer.new()
	box.add_theme_constant_override(&"separation", UiTokens.px(gap_units))
	return box


static func _label(text: String, variation: StringName) -> Label:
	var label := Label.new()
	label.theme_type_variation = variation
	label.text = text
	return label
