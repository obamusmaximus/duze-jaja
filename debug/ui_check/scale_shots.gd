extends SceneTree
## Debug: screenshots the main scene's RTS and strategy HUDs and the options menu at the window's size, for the UI
## scale check (`docs/mechanics/ui.md`). Run windowed: godot --path . --script res://debug/ui_check/scale_shots.gd -- <out_dir> [ui_scale]

func _init() -> void:
	_run.call_deferred()


func _run() -> void:
	var args: PackedStringArray = OS.get_cmdline_user_args()
	var out: String = args[0] if args.size() > 0 else "user://"
	if args.size() > 1:
		GameSettings.ui_scale = float(args[1])
	var scene: PackedScene = load(ProjectSettings.get_setting("application/run/main_scene"))
	root.add_child(scene.instantiate())
	await create_timer(14.0).timeout
	var ui_scale: Node = root.get_node_or_null("UiScale")
	if ui_scale:
		ui_scale.refresh()
	print("window ", root.size, " factor ", root.content_scale_factor, " logical ", root.get_visible_rect().size)
	var hud: Hud = _find_hud(root)
	await _shot(out + "/rts.png")
	hud.show_mode(Hud.Mode.STRATEGY)
	await create_timer(2.0).timeout
	await _shot(out + "/strategy.png")
	quit()


func _shot(path: String) -> void:
	RenderingServer.force_draw()
	await process_frame
	root.get_viewport().get_texture().get_image().save_png(path)


func _find_hud(node: Node) -> Hud:
	if node is Hud:
		return node
	for child: Node in node.get_children():
		var found: Hud = _find_hud(child)
		if found:
			return found
	return null
