class_name OperationEditorPanel
extends VBoxContainer
## The operations panel's editing page (`docs/mechanics/operations.md`, "The map"): the draft's name, a palette of step
## kinds (one with a spot arms the map click; wait for go and land go straight in after the picked step), the route
## helper switch, the steps (pick, move up or down, delete), the squads (click to assign or drop, or add the
## selection's), and SAVE or CANCEL. Edits only the `OperationPlanner`'s draft; SAVE sends it as one order. Used by
## `OperationsModule`; works on any draft, so the preparation phase can show it too.

const KINDS: Array[OperationStep.Kind] = [OperationStep.Kind.DELIVER, OperationStep.Kind.MOVE,
	OperationStep.Kind.ATTACK_MOVE, OperationStep.Kind.SCOUT, OperationStep.Kind.CAPTURE, OperationStep.Kind.GUARD,
	OperationStep.Kind.WAIT_GO, OperationStep.Kind.LAND]

var _context: HudContext
var _name := LineEdit.new()
var _kind_buttons: Dictionary = {}
var _route := Button.new()
var _steps := VBoxContainer.new()
var _steps_scroll := FitScroll.new()
var _squads := VBoxContainer.new()
var _squads_scroll := FitScroll.new()
var _save := Button.new()
var _hint := HudModule.label("", &"LabelHint")
## What the lists showed last; a different one rebuilds them.
var _shown: Array = []
var _draft: OperationDraft


func setup(context: HudContext) -> void:
	_context = context
	add_theme_constant_override(&"separation", UiTokens.UNIT)
	_name.placeholder_text = "OPERATION NAME"
	_name.text_changed.connect(func(text: String) -> void: _context.planner.draft.rename(text))
	_name.text_submitted.connect(func(_text: String) -> void: _name.release_focus())
	add_child(_name)
	add_child(SectionCaption.new("ADD STEP"))
	var palette := GridContainer.new()
	palette.columns = 4
	palette.add_theme_constant_override(&"h_separation", UiTokens.UNIT / 2)
	palette.add_theme_constant_override(&"v_separation", UiTokens.UNIT / 2)
	for kind: OperationStep.Kind in KINDS:
		var button := _button(OperationGlyphs.kind_label(kind), _on_kind.bind(kind))
		button.toggle_mode = OperationStep.has_spot(kind)
		_kind_buttons[kind] = button
		palette.add_child(button)
	add_child(palette)
	_route.text = "ROUTE HELPER"
	_route.toggle_mode = true
	_route.focus_mode = Control.FOCUS_NONE
	_route.toggled.connect(func(on: bool) -> void: _context.planner.set_route(on))
	add_child(_route)
	add_child(SectionCaption.new("STEPS"))
	add_child(_framed(_steps, _steps_scroll))
	var squads_head := HBoxContainer.new()
	var squads_label := SectionCaption.new("SQUADS")
	squads_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	squads_head.add_child(squads_label)
	squads_head.add_child(_button("ADD SELECTED", _on_add_selected))
	add_child(squads_head)
	add_child(_framed(_squads, _squads_scroll))
	var actions := GridContainer.new()
	actions.columns = 2
	actions.add_theme_constant_override(&"h_separation", UiTokens.UNIT)
	_save.text = "SAVE"
	_save.focus_mode = Control.FOCUS_NONE
	_save.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_save.pressed.connect(_on_save)
	actions.add_child(_save)
	actions.add_child(_button("CANCEL", func() -> void: _context.planner.close()))
	add_child(actions)
	_hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	add_child(_hint)
	_context.planner.hinted.connect(func(_text: String) -> void: refresh())


func apply(stats: UiStats) -> void:
	_steps_scroll.cap_units = stats.operation_list_units
	_squads_scroll.cap_units = stats.operation_list_units * 2 / 3
	_hint.custom_minimum_size.x = UiTokens.px(stats.command_panel_units) * 0.6 # Wraps from a width, not a word per line.


func refresh() -> void:
	var planner: OperationPlanner = _context.planner
	var draft: OperationDraft = planner.draft
	if draft == null:
		return
	if draft != _draft: # A newly opened draft: its name goes in once, so typing isn't interrupted.
		_draft = draft
		_name.text = draft.name
		_shown = []
	for kind: OperationStep.Kind in _kind_buttons:
		(_kind_buttons[kind] as Button).set_pressed_no_signal(planner.armed == kind)
	_route.set_pressed_no_signal(planner.route)
	_save.disabled = not draft.is_savable()
	var squads: Array[SquadRecord] = _context.book.squads_of(_context.team)
	var signature: Array = [planner.picked_step, draft.squad_ids]
	for step: OperationStep in draft.steps:
		signature.append([step.kind, step.position])
	for squad: SquadRecord in squads:
		signature.append([squad.id, _context.book.squad_line(squad)])
	if signature != _shown:
		_shown = signature
		_rebuild_steps(draft, planner.picked_step)
		_rebuild_squads(draft, squads)
	_hint.text = planner.hint if planner.hint != "" else _instructions(planner)


func _instructions(planner: OperationPlanner) -> String:
	if OperationStep.has_spot(planner.armed):
		return "Click the map: add %s · drag a step to move it · %s a step: delete · click a squad: assign" % [
				OperationGlyphs.kind_label(planner.armed), KeyBindings.short_text(&"order_click")]
	return "Pick a step; new steps go in after it"


func _rebuild_steps(draft: OperationDraft, picked: int) -> void:
	for child: Node in _steps.get_children():
		child.queue_free()
	if draft.steps.is_empty():
		_steps.add_child(HudModule.label("CLICK THE MAP TO ADD THE FIRST STEP", &"LabelMuted"))
	for i: int in draft.steps.size():
		var row := HBoxContainer.new()
		row.add_theme_constant_override(&"separation", UiTokens.UNIT / 2)
		var pick := _button("%02d  %s" % [i + 1, OperationGlyphs.kind_label(draft.steps[i].kind)], _on_pick_step.bind(i))
		pick.toggle_mode = true
		pick.alignment = HORIZONTAL_ALIGNMENT_LEFT
		pick.set_pressed_no_signal(i == picked)
		row.add_child(pick)
		for pair: Array in [["UP", _on_shift.bind(i, -1)], ["DN", _on_shift.bind(i, 1)], ["DEL", _on_delete.bind(i)]]:
			var small := _button(pair[0], pair[1])
			small.size_flags_horizontal = Control.SIZE_SHRINK_END
			row.add_child(small)
		_steps.add_child(row)


func _rebuild_squads(draft: OperationDraft, squads: Array[SquadRecord]) -> void:
	for child: Node in _squads.get_children():
		child.queue_free()
	if squads.is_empty():
		_squads.add_child(HudModule.label("NO SQUADS YET", &"LabelMuted"))
	for squad: SquadRecord in squads:
		var row := _button(_context.book.squad_line(squad), _on_toggle_squad.bind(squad.id))
		row.toggle_mode = true
		row.alignment = HORIZONTAL_ALIGNMENT_LEFT
		row.set_pressed_no_signal(draft.has_squad(squad.id))
		_squads.add_child(row)


func _framed(list: VBoxContainer, scroll: FitScroll) -> PanelContainer:
	var frame := PanelContainer.new()
	frame.theme_type_variation = &"PanelHatch"
	list.add_theme_constant_override(&"separation", UiTokens.UNIT / 2)
	scroll.add_child(list)
	frame.add_child(scroll)
	return frame


func _button(text: String, action: Callable) -> Button:
	var button := Button.new()
	button.text = text
	button.focus_mode = Control.FOCUS_NONE
	button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	button.pressed.connect(action)
	return button


func _on_kind(kind: OperationStep.Kind) -> void:
	var planner: OperationPlanner = _context.planner
	if OperationStep.has_spot(kind):
		planner.arm(kind)
	else:
		planner.pick_step(planner.draft.insert_step(OperationStep.make(kind), planner.insert_index()))
	refresh()


func _on_pick_step(index: int) -> void:
	_context.planner.pick_step(-1 if _context.planner.picked_step == index else index)


func _on_shift(index: int, by: int) -> void:
	_context.planner.pick_step(_context.planner.draft.shift_step(index, by))


func _on_delete(index: int) -> void:
	_context.planner.draft.remove_step(index)
	_context.planner.pick_step(index - 1)


func _on_toggle_squad(squad_id: int) -> void:
	_context.planner.draft.toggle_squad(squad_id)


func _on_add_selected() -> void:
	_context.planner.draft.add_squads(_context.book.selected_squads(_context.selection, _context.team))


func _on_save() -> void:
	var planner: OperationPlanner = _context.planner
	if not _context.book.is_ready() or not planner.draft.is_savable():
		return
	var order: Order = planner.draft.to_order()
	if _context.book.submit(order):
		planner.close()
		planner.pick(order.operation_id)
		planner.say("")
	else:
		planner.say("NOT SAVED: AN OPERATION NEEDS A STEP")
