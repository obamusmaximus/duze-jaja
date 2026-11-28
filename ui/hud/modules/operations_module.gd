class_name OperationsModule
extends HudModule
## HUD module: the team's operations in the strategy HUD (`docs/mechanics/operations.md`, "The map"). A list (name,
## squads, step, state; click picks one, which brightens its route on the map) with NEW, EDIT, PAUSE or RESUME, GO and
## END. NEW and EDIT open the `OperationEditorPanel` in place of the list. Reads and changes operations only through
## the context's `OperationBook` (the match's, or in preparation the plan, where nothing runs). Shares the
## `OperationPlanner` with the map.

var _list_page := VBoxContainer.new()
var _rows := VBoxContainer.new()
var _empty := label("NO OPERATIONS", &"LabelMuted")
var _new := Button.new()
var _edit := Button.new()
var _pause := Button.new()
var _go := Button.new()
var _end := Button.new()
var _hint := label("", &"LabelHint")
var _editor := OperationEditorPanel.new()
var _scroll := FitScroll.new()
## The operation whose END was pressed once (a second press ends it), 0 for none.
var _confirm_end: int = 0
## What the list showed last; a different one rebuilds the rows.
var _shown: Array = []
var _since_refresh: float = INF


func _title() -> String:
	return "OPERATIONS"


func _build() -> void:
	content.add_child(_list_page)
	_list_page.add_theme_constant_override(&"separation", UiTokens.UNIT)
	var frame := PanelContainer.new()
	frame.theme_type_variation = &"PanelHatch"
	var inner := VBoxContainer.new()
	_empty.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	inner.add_child(_empty)
	_rows.add_theme_constant_override(&"separation", UiTokens.UNIT / 2)
	inner.add_child(_rows)
	_scroll.add_child(inner)
	frame.add_child(_scroll)
	_list_page.add_child(frame)
	var buttons := GridContainer.new()
	buttons.columns = 3
	buttons.add_theme_constant_override(&"h_separation", UiTokens.UNIT)
	buttons.add_theme_constant_override(&"v_separation", UiTokens.UNIT)
	for pair: Array in [[_new, "NEW", _on_new], [_edit, "EDIT", _on_edit], [_end, "END", _on_end],
			[_pause, "PAUSE", _on_pause], [_go, "GO", _on_go]]:
		var button: Button = pair[0]
		button.text = pair[1]
		button.focus_mode = Control.FOCUS_NONE
		button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		button.pressed.connect(pair[2])
		buttons.add_child(button)
	_list_page.add_child(buttons)
	_hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_hint.text = "Select squads, then click a capture point: quick operation"
	_list_page.add_child(_hint)
	content.add_child(_editor)
	_editor.setup(context)
	context.planner.changed.connect(_mark)
	_refresh()


func _apply() -> void:
	custom_minimum_size.x = UiTokens.px(context.stats.command_panel_units)
	_scroll.cap_units = context.stats.operation_list_units
	# A wrapping label with no width is a word per line: hidden in another view's HUD it never gets laid out, and its
	# height made the strategy HUD need 2.5 screens, which shrank every HUD to fit.
	_hint.custom_minimum_size.x = UiTokens.px(context.stats.command_panel_units) * 0.6
	_editor.apply(context.stats)


func _process(delta: float) -> void:
	_since_refresh += delta
	if _since_refresh >= 1.0 / context.stats.readout_rate:
		_since_refresh = 0.0
		_refresh()


func _mark() -> void:
	_since_refresh = INF


func _refresh() -> void:
	var editing: bool = context.planner.is_editing()
	_list_page.visible = not editing
	_editor.visible = editing
	set_active(editing)
	if editing and context.planner.draft.id != 0 and context.book.is_ready() \
			and context.book.get_operation(context.planner.draft.id) == null:
		context.planner.close() # The operation ended while it was being edited.
		context.planner.say("")
		editing = false
		_list_page.visible = true
		_editor.visible = false
		set_active(false)
	if editing:
		set_note("PLANNING")
		_editor.refresh()
		return
	var list: Array[Operation] = context.book.operations_of(context.team)
	set_note(str(list.size()))
	var signature: Array = [context.planner.picked_id]
	for operation: Operation in list:
		signature.append([operation.id, _row_text(operation)])
	if signature != _shown:
		_shown = signature
		_rebuild(list)
	var picked: Operation = context.book.get_operation(context.planner.picked_id)
	if picked == null and context.planner.picked_id != 0:
		context.planner.pick(0)
	if picked == null or picked.id != _confirm_end:
		_confirm_end = 0
	_edit.disabled = picked == null
	_end.disabled = picked == null
	_end.text = "SURE?" if _confirm_end != 0 else ("END" if context.book.runs() else "DEL")
	_pause.visible = context.book.runs()
	_go.visible = context.book.runs()
	_pause.disabled = picked == null or picked.is_done() or picked.slots.is_empty()
	_pause.text = "RESUME" if picked != null and picked.all_paused() else "PAUSE"
	_go.disabled = picked == null or not picked.waits_for_go() or picked.go
	_new.disabled = not context.book.is_ready()


func _rebuild(list: Array[Operation]) -> void:
	for child: Node in _rows.get_children():
		child.queue_free()
	_empty.visible = list.is_empty()
	for operation: Operation in list:
		var row := Button.new()
		row.text = _row_text(operation)
		row.toggle_mode = true
		row.focus_mode = Control.FOCUS_NONE
		row.alignment = HORIZONTAL_ALIGNMENT_LEFT
		row.set_pressed_no_signal(operation.id == context.planner.picked_id)
		row.pressed.connect(context.planner.pick.bind(operation.id))
		_rows.add_child(row)


## Two lines: name and squads; step and state.
func _row_text(operation: Operation) -> String:
	var now: OperationStep = operation.current()
	var step: String = "%02d/%02d %s" % [mini(operation.step + 1, operation.steps.size()), operation.steps.size(),
			OperationGlyphs.kind_label(now.kind) if now != null else "DONE"]
	return "%s · %d SQD\n%s · %s" % [operation.name.to_upper(), operation.slots.size(), step,
			context.book.state_text(operation)]


func _picked() -> Operation:
	return context.book.get_operation(context.planner.picked_id)


func _on_new() -> void:
	context.planner.open(context.team)
	context.planner.draft.add_squads(context.book.selected_squads(context.selection, context.team))


func _on_edit() -> void:
	var picked: Operation = _picked()
	if picked != null:
		context.planner.open(context.team, picked)


func _on_end() -> void:
	var picked: Operation = _picked()
	if picked == null:
		return
	if _confirm_end != picked.id:
		_confirm_end = picked.id
		_mark()
		return
	_confirm_end = 0
	context.book.submit(Order.end_operation(context.team, picked.id))
	_mark()


func _on_pause() -> void:
	var picked: Operation = _picked()
	if picked == null:
		return
	if picked.all_paused():
		context.book.submit(Order.resume_operation(context.team, picked.id))
	else:
		context.book.submit(Order.pause_operation(context.team, picked.id))
	_mark()


func _on_go() -> void:
	var picked: Operation = _picked()
	if picked != null:
		context.book.submit(Order.go_operation(context.team, picked.id))
		_mark()
