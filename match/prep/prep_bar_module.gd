class_name PrepBarModule
extends HudModule
## The preparation map's bar: the time left, what the plan spends, BACK to the squads and READY.

var _time := HudModule.label("00:00", &"LabelDisplaySmall")
var _figures := HudModule.label("", &"LabelCaptionLight")
var _problem := HudModule.label("", &"LabelWarning")
var _ready_button := Button.new()
var _since_refresh: float = INF


func _title() -> String:
	return "PREPARATION · OPERATIONS"


func _build() -> void:
	var row := HBoxContainer.new()
	row.add_theme_constant_override(&"separation", UiTokens.px(2))
	var back := Button.new()
	back.text = "BACK"
	back.focus_mode = Control.FOCUS_NONE
	back.pressed.connect(context.preparation.show_squads)
	row.add_child(back)
	row.add_child(_time)
	_figures.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(_figures)
	_ready_button.text = "READY"
	_ready_button.focus_mode = Control.FOCUS_NONE
	_ready_button.pressed.connect(context.preparation.confirm)
	row.add_child(_ready_button)
	content.add_child(row)
	content.add_child(_problem)


func _process(delta: float) -> void:
	_since_refresh += delta
	if context == null or _since_refresh < 1.0 / context.stats.readout_rate:
		return
	_since_refresh = 0.0
	var plan: PrepPlan = context.preparation.plan
	_time.text = context.preparation.time_text()
	_figures.text = "%d / %d CR   %d / %d CARRYALLS" % [plan.cost(), plan.budget(), plan.carryalls(),
			plan.carryall_limit()]
	_problem.text = plan.problem()
	_problem.visible = _problem.text != ""
	_ready_button.disabled = _problem.visible
