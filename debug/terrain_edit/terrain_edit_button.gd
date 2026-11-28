class_name TerrainEditButton
extends Button
## Debug: a pause menu button that reloads the level into terrain edit mode (`TerrainEditMode`), or out of it. Shown in
## debug builds on a heightmap level (group `terrain_edit_host`). Leaving drops brush edits that weren't saved to the
## PNG.


func _ready() -> void:
	pressed.connect(_switch)


## Called as the pause menu opens: the level only joins the groups once it has loaded.
func refresh() -> void:
	visible = get_tree().get_first_node_in_group(&"terrain_edit_host") != null
	text = "LEAVE TERRAIN EDIT" if _editing() else "EDIT TERRAIN"


func _editing() -> bool:
	return get_tree().get_first_node_in_group(&"terrain_edit") != null


func _switch() -> void:
	TerrainEditMode.request(not _editing())
	get_tree().paused = false
	GameSettings.save()
	get_tree().reload_current_scene()
