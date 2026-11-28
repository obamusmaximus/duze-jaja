class_name ScreenFit
extends Container
## Holds centred panels (menus, overlays, cards) so they can never leave the screen. Give it the full screen and add
## the panel as a child; each visible child is centred at its minimum size inside a margin. When a panel is too big,
## every `FitScroll` inside it gives up height first (the rest scrolls, text stays full size). Whatever still doesn't
## fit (fixed parts, width) is scaled down. Every centred menu goes in one (`docs/mechanics/ui.md`, "Fitting").

## The space kept free between a panel and the screen edge, in base units.
var margin_units: int = UiTokens.SCREEN_MARGIN_UNITS


func _notification(what: int) -> void:
	if what == NOTIFICATION_SORT_CHILDREN:
		_fit()


## The scale that brings `need` inside `room`: 1 when it already fits, never more.
static func scale_for(need: Vector2, room: Vector2) -> float:
	var ratio: Vector2 = room / need.max(Vector2.ONE)
	return clampf(minf(ratio.x, ratio.y), 0.01, 1.0)


func _fit() -> void:
	var margin: Vector2 = Vector2.ONE * UiTokens.px(margin_units)
	var room: Vector2 = (size - margin * 2.0).max(Vector2.ONE)
	for child: Node in get_children():
		var panel := child as Control
		if panel == null or not panel.visible or panel.top_level:
			continue
		_give_height(panel, room.y)
		var need: Vector2 = panel.get_combined_minimum_size()
		var factor: float = scale_for(need, room)
		fit_child_in_rect(panel, Rect2(((size - need * factor) * 0.5).floor(), need))
		panel.scale = Vector2.ONE * factor # After `fit_child_in_rect`, which resets it.


## Lets each scroll in `panel` have the height it wants, then takes back what puts the panel over `room_height`.
func _give_height(panel: Control, room_height: float) -> void:
	var scrolls: Array[FitScroll] = []
	_find_scrolls(panel, scrolls)
	for scroll: FitScroll in scrolls:
		scroll.set_height(scroll.wanted_height())
	for scroll: FitScroll in scrolls:
		var over: float = panel.get_combined_minimum_size().y - room_height
		if over > 0.0:
			scroll.set_height(maxf(scroll.custom_minimum_size.y - over, UiTokens.px(scroll.least_units)))


static func _find_scrolls(node: Node, found: Array[FitScroll]) -> void:
	if node is FitScroll:
		found.append(node)
	for child: Node in node.get_children():
		if not (child is Control and not (child as Control).visible):
			_find_scrolls(child, found)
