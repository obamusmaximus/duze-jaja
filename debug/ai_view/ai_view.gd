extends CanvasLayer
## Debug: `debug_show_ai` (8) shows what the AI commanders think (`docs/mechanics/ai.md`), in the RTS and bird's-eye
## views (off while the local team has a pilot). On the map (`ai_view_map.gd`): each capture point as the AI knows it
## with own and threat bars and its hold and push scores, the goals (push staging, gather ring, attack arrow; hold
## rings), every AI squad with its role and a line to its goal, the contacts and last-known records it reads, and its
## recent orders as fading arrows. A panel (`ai_view_panel.gd`): opening, bank, think cost, goals with their reasons,
## point scores, squad roles and the latest decisions. Finds the AI through the `ai_commanders` group; the simulation
## never reads any of it.

const MapLayer := preload("res://debug/ai_view/ai_view_map.gd")
const PanelLayer := preload("res://debug/ai_view/ai_view_panel.gd")
const TOOL_THEME: Theme = preload("res://debug/tuning/tuning_theme.tres")

var _map := MapLayer.new()
var _panel := PanelLayer.new()
var _issuer: CommandIssuer


func _ready() -> void:
	layer = 49
	visible = false
	for part: Control in [_map, _panel]:
		part.theme = TOOL_THEME
		part.mouse_filter = Control.MOUSE_FILTER_IGNORE
		part.set_anchors_preset(Control.PRESET_FULL_RECT)
		add_child(part)


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed(&"debug_show_ai"):
		get_viewport().set_input_as_handled()
		visible = not visible


func _process(_delta: float) -> void:
	if not visible:
		return
	if _issuer == null:
		_issuer = get_tree().get_first_node_in_group(&"command_issuer") as CommandIssuer
	var piloting: bool = _issuer != null and _issuer.seats != null \
			and _issuer.seats.unit_id_of(MatchLevel.PLAYER_TEAM) != 0
	var commanders: Array[AiCommander] = []
	for node: Node in get_tree().get_nodes_in_group(&"ai_commanders"):
		commanders.append(node as AiCommander)
	_map.visible = not piloting
	_panel.visible = not piloting
	_map.commanders = commanders
	_panel.commanders = commanders
	_map.queue_redraw()
	_panel.queue_redraw()
