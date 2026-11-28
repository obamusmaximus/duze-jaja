class_name TrialButton
extends Button
## A pause menu button that reloads the level into a match trial (`docs/mechanics/match.md`). Shown on a level with
## opening plans (group `trial_host`); during a trial it starts it over.


func _ready() -> void:
	pressed.connect(_start)


## Called as the pause menu opens: the level only joins the groups once it has loaded.
func refresh() -> void:
	visible = get_tree().get_first_node_in_group(&"trial_host") != null
	text = "RESTART MATCH TRIAL" if get_tree().get_first_node_in_group(&"match_trial") != null else "START MATCH TRIAL"


func _start() -> void:
	MatchTrial.request()
	get_tree().paused = false
	GameSettings.save()
	get_tree().reload_current_scene()
