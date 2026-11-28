class_name MatchBanner
extends CanvasLayer
## The end of a match trial on screen (`docs/mechanics/match.md`): victory or defeat, the time it took, and a new
## trial or playing on. A view: it reads `MatchRules` and changes nothing in the match.

## Above the HUD, below the pause menu.
const LAYER: int = 50

var _team: int = 0
var _rules: MatchRules
var _card := PanelContainer.new()
var _title := Label.new()
var _detail := Label.new()


func setup(rules: MatchRules, team: int) -> void:
	_rules = rules
	_team = team
	layer = LAYER
	visible = false
	var fit := ScreenFit.new()
	fit.set_anchors_preset(Control.PRESET_FULL_RECT)
	fit.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(fit)
	var column := VBoxContainer.new()
	column.add_theme_constant_override(&"separation", UiTokens.UNIT * 3)
	_title.theme_type_variation = &"LabelHeading"
	_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	column.add_child(_title)
	_detail.theme_type_variation = &"LabelCaption"
	_detail.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	column.add_child(_detail)
	var again := Button.new()
	again.text = "NEW TRIAL"
	again.pressed.connect(_new_trial)
	column.add_child(again)
	var stay := Button.new()
	stay.text = "KEEP PLAYING"
	stay.pressed.connect(hide)
	column.add_child(stay)
	_card.add_child(column)
	fit.add_child(_card)
	rules.won.connect(_show_result)


func _show_result(winner: int) -> void:
	_title.text = "VICTORY" if winner == _team else "DEFEAT"
	var seconds: int = floori(_rules.seconds())
	_detail.text = "%s EVERY CAPTURE POINT  ·  %02d:%02d" % [
			"YOU HOLD" if winner == _team else "THE ENEMY HOLDS", seconds / 60, seconds % 60]
	show()


func _new_trial() -> void:
	MatchTrial.request()
	get_tree().reload_current_scene()
