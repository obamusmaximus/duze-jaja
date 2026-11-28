@tool
class_name StyleBoxFrame
extends StyleBox
## A flat panel with a thin border and brighter corner ticks (short L marks over the border at the corners), the
## look of an instrument's frame: the HUD's module bodies. Hard edges; the ticks are the one weight, never thicker.

@export var fill: Color = UiTokens.GRAPHITE
@export var border: Color = UiTokens.RULE
@export var tick: Color = UiTokens.BONE
## Length of each arm of a corner tick, in pixels.
@export var tick_length: float = UiTokens.UNIT * 2
## Ticks on the top corners too (off under a header strip, where the strip already marks the top).
@export var top_ticks: bool = true


func _draw(to_canvas_item: RID, rect: Rect2) -> void:
	var server := RenderingServer
	server.canvas_item_add_rect(to_canvas_item, rect, fill)
	var w: float = UiTokens.BORDER
	if border.a > 0.0:
		server.canvas_item_add_rect(to_canvas_item, Rect2(rect.position, Vector2(rect.size.x, w)), border)
		server.canvas_item_add_rect(to_canvas_item, Rect2(rect.position + Vector2(0, rect.size.y - w), Vector2(rect.size.x, w)), border)
		server.canvas_item_add_rect(to_canvas_item, Rect2(rect.position, Vector2(w, rect.size.y)), border)
		server.canvas_item_add_rect(to_canvas_item, Rect2(rect.position + Vector2(rect.size.x - w, 0), Vector2(w, rect.size.y)), border)
	var arm: float = minf(tick_length, minf(rect.size.x, rect.size.y) * 0.5)
	for corner: Vector2 in [Vector2(0, 0), Vector2(1, 0), Vector2(0, 1), Vector2(1, 1)]:
		if corner.y == 0.0 and not top_ticks:
			continue
		var x: float = rect.position.x + (rect.size.x - arm if corner.x > 0.0 else 0.0)
		var y: float = rect.position.y + (rect.size.y - w if corner.y > 0.0 else 0.0)
		server.canvas_item_add_rect(to_canvas_item, Rect2(x, y, arm, w), tick)
		x = rect.position.x + (rect.size.x - w if corner.x > 0.0 else 0.0)
		y = rect.position.y + (rect.size.y - arm if corner.y > 0.0 else 0.0)
		server.canvas_item_add_rect(to_canvas_item, Rect2(x, y, w, arm), tick)
