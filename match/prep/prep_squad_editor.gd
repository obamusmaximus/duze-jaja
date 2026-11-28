class_name PrepSquadEditor
extends VBoxContainer
## The picked squad's page on the preparation screen: name, job, how many of each unit type, guard supply, and the
## buttons to save it for reuse or drop it from the plan. A type the limits or the squad's kind refuse can't be added.

## A squad was saved for reuse.
signal squad_saved

var _plan: PrepPlan
var _squad_id: int = 0
var _empty := HudModule.label("NO SQUAD PICKED", &"LabelMuted")
var _page := VBoxContainer.new()
var _name := LineEdit.new()
var _job := OptionButton.new()
## Type id to {"count": Label, "less": Button, "more": Button}.
var _rows: Dictionary = {}
var _supply := Button.new()
var _save: Button
var _note := HudModule.label("", &"LabelMuted")


func setup(plan: PrepPlan, stats: UiStats) -> void:
	_plan = plan
	add_child(_empty)
	_page.add_theme_constant_override(&"separation", UiTokens.UNIT)
	add_child(_page)
	_name.placeholder_text = "SQUAD NAME"
	_name.text_changed.connect(func(text: String) -> void: _plan.rename_squad(_squad_id, text))
	_name.text_submitted.connect(func(_text: String) -> void: _name.release_focus())
	_page.add_child(_name)
	for job: String in SquadSpec.Job.keys():
		_job.add_item(job)
	_job.focus_mode = Control.FOCUS_NONE
	_job.item_selected.connect(func(index: int) -> void: _plan.set_job(_squad_id, index as SquadSpec.Job))
	_page.add_child(_job)
	var list := VBoxContainer.new()
	list.add_theme_constant_override(&"separation", UiTokens.UNIT / 2)
	for type: UnitStats in UnitCatalog.TYPES:
		list.add_child(_type_row(type, stats))
	_page.add_child(list)
	_supply.toggle_mode = true
	_supply.focus_mode = Control.FOCUS_NONE
	_supply.toggled.connect(func(on: bool) -> void: _plan.set_supplied(_squad_id, on))
	_page.add_child(_supply)
	var actions := HBoxContainer.new()
	actions.add_theme_constant_override(&"separation", UiTokens.UNIT)
	_save = PrepSquadScreen._button("SAVE FOR REUSE", _on_save)
	actions.add_child(_save)
	actions.add_child(PrepSquadScreen._button("REMOVE", func() -> void: _plan.remove_squad(_squad_id)))
	_page.add_child(actions)
	_note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_page.add_child(_note)


## Shows squad `squad_id` as the plan has it now (none: the empty note).
func show_squad(squad_id: int) -> void:
	var squad: SquadRecord = _plan.get_squad(squad_id)
	var switched: bool = squad_id != _squad_id
	_squad_id = squad_id
	_empty.visible = squad == null
	_page.visible = squad != null
	if squad == null:
		return
	if switched:
		_note.text = ""
	if switched or not _name.has_focus(): # Typing isn't interrupted.
		_name.text = squad.display_name
	_job.select(squad.job)
	for type: UnitStats in UnitCatalog.TYPES:
		var id: StringName = UnitCatalog.id_of(type)
		var row: Dictionary = _rows[id]
		var count: int = squad.roster.count(String(id))
		(row["count"] as Label).text = str(count)
		(row["less"] as Button).disabled = count == 0
		var refusal: String = _plan.refusal_to_grow(squad_id, id)
		(row["more"] as Button).disabled = refusal != ""
		(row["more"] as Button).tooltip_text = refusal
	_supply.set_pressed_no_signal(squad.supplied)
	_supply.text = "GUARD SUPPLY: %s" % ("ON" if squad.supplied else "OFF")
	_supply.visible = not squad.squadron
	_save.disabled = squad.roster.is_empty()


## "4 TROOPER, 1 IFV".
static func make_up(type_ids: PackedStringArray) -> String:
	var counts: Dictionary = {}
	for type: UnitStats in PrepPlan.types_of(type_ids):
		counts[type.display_name] = int(counts.get(type.display_name, 0)) + 1
	var parts := PackedStringArray()
	for type_name: String in counts:
		parts.append("%d %s" % [counts[type_name], type_name])
	return ", ".join(parts).to_upper()


func _type_row(type: UnitStats, stats: UiStats) -> HBoxContainer:
	var id: StringName = UnitCatalog.id_of(type)
	var row := HBoxContainer.new()
	row.add_theme_constant_override(&"separation", UiTokens.UNIT)
	var title := HudModule.label("%s  %d" % [type.display_name.to_upper(), type.cost], &"LabelCaptionLight")
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title.clip_text = true
	row.add_child(title)
	var less := PrepSquadScreen._button("-", func() -> void: _plan.remove_unit(_squad_id, id))
	var count := HudModule.label("0", &"LabelNumber")
	count.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	count.custom_minimum_size.x = UiTokens.px(stats.prep_step_units)
	var more := PrepSquadScreen._button("+", func() -> void: _plan.add_unit(_squad_id, id))
	for button: Button in [less, more]:
		button.size_flags_horizontal = Control.SIZE_SHRINK_END
		button.custom_minimum_size.x = UiTokens.px(stats.prep_step_units)
	row.add_child(less)
	row.add_child(count)
	row.add_child(more)
	_rows[id] = {"count": count, "less": less, "more": more}
	return row


func _on_save() -> void:
	var squad: SquadRecord = _plan.get_squad(_squad_id)
	if squad == null or squad.roster.is_empty():
		return
	var spec := SquadSpec.new()
	spec.display_name = squad.display_name
	spec.job = squad.job
	spec.type_ids = squad.roster.duplicate()
	PrepStore.save_squad(spec, squad.supplied)
	_note.text = "SAVED AS %s" % squad.display_name.to_upper()
	squad_saved.emit()
