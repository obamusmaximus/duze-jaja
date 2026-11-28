class_name TestUnitsButton
extends Button
## Debug: a pause menu button that puts test units on the battlefield, which starts without them, for feel passes
## (`TestUnitSpawner`). Works once per level load, on the level in the group `test_unit_host`. How many of each:
## `tuning/test_units_default.tres` (Debug tab).

const COUNTS: TestUnitStats = preload("res://tuning/test_units_default.tres")

var _used: bool = false


func _ready() -> void:
	pressed.connect(_spawn)


## Called as the pause menu opens: the level only joins the group once it has loaded.
func refresh() -> void:
	visible = OS.is_debug_build() and get_tree().get_first_node_in_group(&"test_unit_host") != null
	disabled = _used


func _spawn() -> void:
	var host := get_tree().get_first_node_in_group(&"test_unit_host") as BattlefieldLevel
	if host == null or _used:
		return
	TestUnitSpawner.spawn(host, COUNTS)
	_used = true
	disabled = true
