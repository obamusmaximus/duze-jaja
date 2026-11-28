class_name PrepSquadsModule
extends HudModule
## The preparation map's squad list, standing in for a unit selection: click squads to pick them, then click a capture
## point for a quick operation, or add them to the operation being edited. Each row says which operation a squad is in.

var _rows := VBoxContainer.new()
var _scroll := FitScroll.new()


func _title() -> String:
	return "SQUADS"


func _build() -> void:
	var frame := PanelContainer.new()
	frame.theme_type_variation = &"PanelHatch"
	_rows.add_theme_constant_override(&"separation", UiTokens.UNIT / 2)
	_rows.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_scroll.add_child(_rows)
	frame.add_child(_scroll)
	content.add_child(frame)
	var hint := label("PICK SQUADS, THEN CLICK A CAPTURE POINT", &"LabelMuted")
	hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	content.add_child(hint)
	_book().picks_changed.connect(_refresh)
	context.preparation.plan.changed.connect(_refresh)
	context.preparation.phase_changed.connect(_refresh)
	_refresh()


func _apply() -> void:
	custom_minimum_size.x = UiTokens.px(context.stats.strategy_panel_units)
	_scroll.cap_units = context.stats.prep_list_units


func _book() -> PlanOperationBook:
	return context.book as PlanOperationBook


func _refresh() -> void:
	var plan: PrepPlan = context.preparation.plan
	set_note(str(plan.squads.size()))
	for child: Node in _rows.get_children():
		_rows.remove_child(child)
		child.queue_free()
	if plan.squads.is_empty():
		_rows.add_child(label("NO SQUADS YET", &"LabelMuted"))
	var picks: PackedInt32Array = _book().picks
	for squad: SquadRecord in plan.squads:
		var operation: Operation = plan.operation_of(squad.id)
		var row := Button.new()
		row.text = "%s\n%s" % [context.book.squad_line(squad),
				operation.name.to_upper() if operation != null else "NO ORDERS"]
		row.toggle_mode = true
		row.focus_mode = Control.FOCUS_NONE
		row.alignment = HORIZONTAL_ALIGNMENT_LEFT
		row.clip_text = true
		row.tooltip_text = PrepSquadEditor.make_up(squad.roster)
		row.set_pressed_no_signal(picks.has(squad.id))
		row.pressed.connect(_book().toggle_pick.bind(squad.id))
		_rows.add_child(row)
