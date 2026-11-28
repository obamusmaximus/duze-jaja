class_name PrepSquadScreen
extends CanvasLayer
## Phase one of preparation: composing the opening's squads and squadrons. Three columns: what to add (presets, saved
## squads, an empty one), the plan's squads, and the picked squad's make-up (`PrepSquadEditor`). The budget and
## carryall counts follow every change. A view: it edits only the `PrepPlan`.

## Above the HUD, under the pause menu.
const LAYER: int = 20

var _preparation: Preparation
var _plan: PrepPlan
var _stats: UiStats
var _budget := HudModule.label("", &"LabelNumber")
var _carryalls := HudModule.label("", &"LabelNumber")
var _bank := HudModule.label("", &"LabelNumber")
var _time := HudModule.label("", &"LabelNumber")
var _presets := VBoxContainer.new()
var _saved := VBoxContainer.new()
var _squads := VBoxContainer.new()
var _editor := PrepSquadEditor.new()
var _problem := HudModule.label("", &"LabelWarning")
var _ready_button: Button
var _picked_id: int = 0
## The saved squads as last read from disk.
var _saved_groups: Array[OpeningPlan.Group] = []


func setup(preparation: Preparation, stats: UiStats) -> void:
	_preparation = preparation
	_plan = preparation.plan
	_stats = stats
	layer = LAYER
	var shade := PanelContainer.new() # Dims the map behind and keeps clicks off it.
	shade.theme_type_variation = &"PanelDeep"
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(shade)
	var fit := ScreenFit.new()
	fit.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(fit)
	var card := VBoxContainer.new()
	card.add_theme_constant_override(&"separation", 0)
	fit.add_child(card)
	var header := PanelContainer.new()
	header.theme_type_variation = &"ModuleHeader"
	header.add_child(HudModule.label("PREPARATION · SQUADS", &"LabelCaptionDark"))
	card.add_child(header)
	var body := PanelContainer.new()
	body.theme_type_variation = &"ModuleBody"
	card.add_child(body)
	var content := _stack(2)
	body.add_child(content)
	var figures := HBoxContainer.new()
	figures.add_theme_constant_override(&"separation", UiTokens.px(4))
	for pair: Array in [["BUDGET", _budget], ["CARRYALLS", _carryalls], ["TO BANK", _bank], ["TIME", _time]]:
		var figure := _stack(0)
		figure.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		figure.add_child(HudModule.label(pair[0], &"LabelMuted"))
		figure.add_child(pair[1])
		figures.add_child(figure)
	content.add_child(figures)
	var columns := HBoxContainer.new()
	columns.add_theme_constant_override(&"separation", UiTokens.px(2))
	content.add_child(columns)
	_build_add_column(_column(columns, "ADD"))
	_build_plan_column(_column(columns, "YOUR SQUADS"))
	var editor_column: VBoxContainer = _column(columns, "SQUAD")
	editor_column.add_child(_editor)
	_editor.setup(_plan, _stats)
	_editor.squad_saved.connect(_read_saved)
	var footer := HBoxContainer.new()
	footer.add_theme_constant_override(&"separation", UiTokens.px(2))
	_problem.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	footer.add_child(_problem)
	footer.add_child(_button("TO THE MAP", preparation.show_map))
	_ready_button = _button("READY", preparation.confirm)
	footer.add_child(_ready_button)
	content.add_child(footer)
	_plan.changed.connect(_refresh)
	preparation.phase_changed.connect(_refresh)
	if not _plan.squads.is_empty():
		_picked_id = _plan.squads[0].id
	_read_saved()


func _process(_delta: float) -> void:
	if visible:
		_time.text = _preparation.time_text()


func _build_add_column(column: VBoxContainer) -> void:
	column.add_child(_button("NEW EMPTY SQUAD", _on_new))
	var list := _stack(1)
	list.add_child(HudModule.label("PRESETS", &"LabelMuted"))
	list.add_child(_presets)
	list.add_child(HudModule.label("SAVED", &"LabelMuted"))
	list.add_child(_saved)
	column.add_child(_scrolled(list))


func _build_plan_column(column: VBoxContainer) -> void:
	column.add_child(_scrolled(_squads))


func _read_saved() -> void:
	_saved_groups = PrepStore.saved_squads()
	_refresh()


func _refresh() -> void:
	var cost: int = _plan.cost()
	_budget.text = "%d / %d" % [cost, _plan.budget()]
	_budget.theme_type_variation = &"LabelWarning" if cost > _plan.budget() else &"LabelNumber"
	var carryalls: int = _plan.carryalls()
	_carryalls.text = "%d / %d" % [carryalls, _plan.carryall_limit()]
	_carryalls.theme_type_variation = &"LabelWarning" if carryalls > _plan.carryall_limit() else &"LabelNumber"
	_bank.text = str(maxi(_plan.budget() - cost, 0))
	var problem: String = _plan.problem()
	_problem.text = problem
	_ready_button.disabled = problem != ""
	if _plan.get_squad(_picked_id) == null:
		_picked_id = 0 if _plan.squads.is_empty() else _plan.squads.back().id
	_rebuild_presets()
	_rebuild_saved()
	_rebuild_squads()
	_editor.show_squad(_picked_id)


func _rebuild_presets() -> void:
	_clear(_presets)
	for preset: SquadStats in SquadPresets.ALL:
		_presets.add_child(_add_button(preset.to_spec(), true))


func _rebuild_saved() -> void:
	_clear(_saved)
	if _saved_groups.is_empty():
		_saved.add_child(HudModule.label("NONE YET", &"LabelMuted"))
	for group: OpeningPlan.Group in _saved_groups:
		var row := HBoxContainer.new()
		row.add_theme_constant_override(&"separation", UiTokens.UNIT / 2)
		row.add_child(_add_button(group.spec, group.supplied))
		var delete := _button("DEL", _on_delete_saved.bind(group.spec.display_name))
		delete.size_flags_horizontal = Control.SIZE_SHRINK_END
		row.add_child(delete)
		_saved.add_child(row)


## A button that adds a copy of `spec`; off, with the reason as its tooltip, when the limits refuse it.
func _add_button(spec: SquadSpec, supplied: bool) -> Button:
	var button := _button("%s  %d" % [spec.display_name.to_upper(), spec.cost()], _on_add.bind(spec, supplied))
	button.alignment = HORIZONTAL_ALIGNMENT_LEFT
	button.clip_text = true
	var refusal: String = _plan.refusal_to_add(spec.type_ids)
	button.disabled = refusal != ""
	button.tooltip_text = refusal if refusal != "" else PrepSquadEditor.make_up(spec.type_ids)
	return button


func _rebuild_squads() -> void:
	_clear(_squads)
	if _plan.squads.is_empty():
		_squads.add_child(HudModule.label("ADD A SQUAD TO BEGIN", &"LabelMuted"))
	for squad: SquadRecord in _plan.squads:
		var carryalls: int = _plan.carryalls_of(squad.roster)
		var transport: String = "FLIES ITSELF" if squad.squadron else "%d CARRYALL%s" % [carryalls, "" if carryalls == 1 else "S"]
		if squad.roster.is_empty():
			transport = "EMPTY, LEFT OUT"
		var row := _button("%s\n%d UNITS · %d CR · %s" % [squad.display_name.to_upper(), squad.roster.size(),
				PrepPlan.cost_of(squad.roster), transport], _on_pick.bind(squad.id))
		row.alignment = HORIZONTAL_ALIGNMENT_LEFT
		row.clip_text = true
		row.toggle_mode = true
		row.set_pressed_no_signal(squad.id == _picked_id)
		_squads.add_child(row)


func _on_new() -> void:
	var squad: SquadRecord = _plan.add_squad(_free_name("Squad"), SquadSpec.Job.ASSAULT)
	_pick_new(squad)


func _on_add(spec: SquadSpec, supplied: bool) -> void:
	_pick_new(_plan.add_squad(_free_name(spec.display_name), spec.job, spec.type_ids, supplied))


func _pick_new(squad: SquadRecord) -> void:
	if squad != null:
		_on_pick(squad.id)


func _on_pick(squad_id: int) -> void:
	_picked_id = squad_id
	_refresh()


func _on_delete_saved(squad_name: String) -> void:
	PrepStore.delete_squad(squad_name)
	_read_saved()


## `base`, or with the first number that makes it unused in the plan.
func _free_name(base: String) -> String:
	var taken: Array = _plan.squads.map(func(squad: SquadRecord) -> String: return squad.display_name.to_upper())
	var candidate: String = base
	var n: int = 2
	while taken.has(candidate.to_upper()):
		candidate = "%s %d" % [base, n]
		n += 1
	return candidate


func _column(into: HBoxContainer, title: String) -> VBoxContainer:
	var column := _stack(1)
	column.custom_minimum_size.x = UiTokens.px(_stats.prep_column_units)
	column.add_child(HudModule.label(title, &"LabelHeading"))
	into.add_child(column)
	return column


func _scrolled(list: VBoxContainer) -> PanelContainer:
	var frame := PanelContainer.new()
	frame.theme_type_variation = &"PanelHatch"
	var scroll := FitScroll.new()
	scroll.preferred_units = _stats.prep_list_units
	list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(list)
	frame.add_child(scroll)
	return frame


static func _stack(gap_units: int) -> VBoxContainer:
	var stack := VBoxContainer.new()
	stack.add_theme_constant_override(&"separation", UiTokens.px(gap_units))
	return stack


static func _clear(list: Container) -> void:
	for child: Node in list.get_children():
		list.remove_child(child)
		child.queue_free()


static func _button(text: String, action: Callable) -> Button:
	var button := Button.new()
	button.text = text
	button.focus_mode = Control.FOCUS_NONE
	button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	button.pressed.connect(action)
	return button
