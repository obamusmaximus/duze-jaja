class_name TestUnitsButton
extends Button
## Debug: a pause menu button that puts the test units back on a level that starts without them (the isthmus), for
## feel passes. Works once per level load, on the level in the group `test_unit_host` (its `spawn_test_units`). How
## many of each come is the Test units group of `tuning/battlefield_default.tres` (Map tab); where they go is the
## level's own.

const COUNTS: BattlefieldStats = preload("res://tuning/battlefield_default.tres")

var _used: bool = false


func _ready() -> void:
	pressed.connect(_spawn)


## Called as the pause menu opens: the level only joins the group once it has loaded.
func refresh() -> void:
	visible = OS.is_debug_build() and get_tree().get_first_node_in_group(&"test_unit_host") != null
	disabled = _used


func _spawn() -> void:
	var host: Node = get_tree().get_first_node_in_group(&"test_unit_host")
	if host == null or _used:
		return
	host.call(&"spawn_test_units", COUNTS)
	_used = true
	disabled = true
