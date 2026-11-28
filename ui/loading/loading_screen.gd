class_name LoadingScreen
extends CanvasLayer
## The full-screen cover over a level load (`docs/mechanics/ui.md`, "Loading screen"): the level's name, how far the
## load is and a row per stage. It runs while the level under it is frozen and swallows input until `finish()`, which
## traces it away with the HUD swap's glitch (`HudReveal`), in columns falling down the screen, and frees it.
## A view: the level tells it what is done.

## Above the HUD, the pause menu and the controls menu.
const LAYER: int = 110
## Rendered frames drawn behind the cover before it lifts, so the first frames' hitches stay hidden.
const SETTLE_FRAMES: int = 4

var _stats: UiStats
var _root := Control.new()
## Stage id to {"cell": PanelContainer, "tag": PanelContainer, "status": Label}.
var _rows: Dictionary = {}
var _done: int = 0
var _figure := Label.new()
var _finishing: bool = false


## `stages` is the rows in order, each [id, name]. Call once the node is in the tree.
func setup(stats: UiStats, title: String, stages: Array[Array]) -> void:
	_stats = stats
	layer = LAYER
	process_mode = Node.PROCESS_MODE_ALWAYS
	_root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(_root)
	var backdrop := ColorRect.new()
	backdrop.color = UiTokens.BLACK
	backdrop.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_root.add_child(backdrop)
	var center := ScreenFit.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_root.add_child(center)
	var card: VBoxContainer = _stack(0)
	card.custom_minimum_size.x = UiTokens.px(_stats.loading_width_units)
	center.add_child(card)
	var header: PanelContainer = _panel(&"ModuleHeader")
	header.add_child(_label(&"LabelCaptionDark", "LOADING"))
	card.add_child(header)
	var body: PanelContainer = _panel(&"ModuleBody")
	card.add_child(body)
	var content: VBoxContainer = _stack(2)
	body.add_child(content)
	var heading := HBoxContainer.new()
	content.add_child(heading)
	var name_label: Label = _label(&"LabelTitle", title.to_upper())
	name_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	name_label.size_flags_vertical = Control.SIZE_SHRINK_END
	heading.add_child(name_label)
	_figure.theme_type_variation = &"LabelDisplay"
	heading.add_child(_figure)
	var bar := HBoxContainer.new()
	bar.add_theme_constant_override(&"separation", UiTokens.px(1))
	content.add_child(bar)
	var list: VBoxContainer = _stack(1)
	content.add_child(list)
	for stage: Array in stages:
		var cell: PanelContainer = _panel(&"PanelHatch")
		cell.custom_minimum_size.y = UiTokens.px(3)
		cell.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		bar.add_child(cell)
		var row := HBoxContainer.new()
		list.add_child(row)
		var stage_label: Label = _label(&"LabelCaptionLight", (stage[1] as String).to_upper())
		stage_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(stage_label)
		var tag: PanelContainer = _panel(&"Tag")
		tag.custom_minimum_size.x = UiTokens.px(_stats.loading_tag_units)
		row.add_child(tag)
		var status: Label = _label(&"LabelMuted", "")
		status.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		tag.add_child(status)
		_rows[stage[0]] = {"cell": cell, "tag": tag, "status": status}
		_show_state(stage[0], &"Tag", &"LabelMuted", "WAITING")
	_show_figure()


## Marks stage `id` as running.
func begin(id: StringName) -> void:
	_show_state(id, &"TagLight", &"LabelCaptionDark", "RUNNING")


## Marks stage `id` as done. The bar's cells fill from the left, whichever stage finished.
func complete(id: StringName) -> void:
	_show_state(id, &"TagAccent", &"LabelCaptionDark", "DONE")
	var cells: Array = _rows.values()
	(cells[_done]["cell"] as PanelContainer).theme_type_variation = &"PanelAccent"
	_done += 1
	_show_figure()


## Returns once the screen as it stands has been drawn, so blocking work can follow.
func drawn() -> void:
	# Two process frames: the first can come before this frame is drawn.
	await get_tree().process_frame
	await get_tree().process_frame


## Holds a beat, then gives the game its input back, traces the cover away and frees it.
func finish() -> void:
	if _finishing:
		return
	_finishing = true
	for i: int in SETTLE_FRAMES:
		await get_tree().process_frame
	await get_tree().create_timer(_stats.loading_hold, true, false, true).timeout
	set_process_input(false)
	_ignore_mouse(_root)
	var reveal := HudReveal.new(_root, SIDE_BOTTOM) # From the bottom edge, so the top goes first.
	reveal.apply_stats(_stats)
	reveal.set_trace(_stats.loading_cell, _stats.loading_band, _stats.loading_jitter, _stats.loading_head)
	var tween: Tween = create_tween()
	tween.set_ignore_time_scale(true)
	tween.tween_method(reveal.set_progress, 1.0, 0.0, _stats.loading_fade_time)
	await tween.finished
	queue_free()


## Nothing under the cover may be played: no pause, keybind page or orders.
func _input(_event: InputEvent) -> void:
	get_viewport().set_input_as_handled()


func _show_state(id: StringName, tag: StringName, text_style: StringName, text: String) -> void:
	var row: Dictionary = _rows[id]
	(row["tag"] as PanelContainer).theme_type_variation = tag
	var status: Label = row["status"]
	status.theme_type_variation = text_style
	status.text = text


func _show_figure() -> void:
	_figure.text = "%d%%" % roundi(100.0 * _done / maxi(_rows.size(), 1))


static func _ignore_mouse(node: Node) -> void:
	if node is Control:
		(node as Control).mouse_filter = Control.MOUSE_FILTER_IGNORE
	for child: Node in node.get_children():
		_ignore_mouse(child)


static func _stack(gap_units: int) -> VBoxContainer:
	var box := VBoxContainer.new()
	box.add_theme_constant_override(&"separation", UiTokens.px(gap_units))
	return box


static func _panel(variation: StringName) -> PanelContainer:
	var panel := PanelContainer.new()
	panel.theme_type_variation = variation
	return panel


static func _label(variation: StringName, text: String) -> Label:
	var label := Label.new()
	label.theme_type_variation = variation
	label.text = text
	return label
