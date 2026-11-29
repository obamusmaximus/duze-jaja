class_name OperationGlyphs
extends RefCounted
## Drawing for the operations map (`docs/mechanics/operations.md`, "The map"): the mark and colour of each step kind,
## capture point hexagons, marching chevrons, corner brackets and small text tags. Static helpers that draw on the
## canvas item they are given; colours come from `UiTokens`. Every line is laid over a black edge so it reads on
## any ground, as the strategy overlay's marks do.

const EDGE: float = 2.0


static func kind_color(kind: OperationStep.Kind) -> Color:
	match kind:
		OperationStep.Kind.MOVE:
			return UiTokens.GREEN
		OperationStep.Kind.ATTACK_MOVE:
			return UiTokens.ORANGE
		OperationStep.Kind.SCOUT:
			return UiTokens.VIOLET
		OperationStep.Kind.CAPTURE, OperationStep.Kind.GUARD:
			return UiTokens.CYAN
		OperationStep.Kind.WAIT_GO:
			return UiTokens.BONE
	return UiTokens.OFF_WHITE # Deliver, land.


static func kind_label(kind: OperationStep.Kind) -> String:
	match kind:
		OperationStep.Kind.ATTACK_MOVE:
			return "ATTACK"
		OperationStep.Kind.WAIT_GO:
			return "WAIT GO"
	return String(OperationStep.Kind.keys()[kind])


## An operation's state in a word or two, for the map and the panel, with how many squads direct orders have taken off
## it for now ("· 2 DETACHED").
static func state_text(operation: Operation) -> String:
	if operation.is_done():
		return "COMPLETE"
	if operation.slots.is_empty():
		return "NO SQUADS"
	var detached: int = operation.detached_count()
	var off: String = "" if detached == 0 else " · %d DETACHED" % detached
	if operation.all_paused():
		return "PAUSED"
	if operation.slots.values().all(func(slot: Operation.Slot) -> bool: return slot.is_off()):
		return "DETACHED" if detached == operation.slots.size() else "PAUSED" + off
	if operation.waits_for_go() and not operation.go:
		return ("GUARDING" if operation.current().kind == OperationStep.Kind.GUARD else "AWAITING GO") + off
	return "RUNNING" + off


## A step's mark at `at`: deliver a square with a drop chevron, move a ring, attack a ring with crosshair ticks, scout
## a triangle, capture a hexagon round a hexagon, guard a diamond with a bar, wait for go a gate, land a ringed H.
static func step_mark(canvas: CanvasItem, at: Vector2, kind: OperationStep.Kind, r: float, width: float,
		alpha: float) -> void:
	var color: Color = kind_color(kind)
	color.a = alpha
	canvas.draw_circle(at, r * 1.15, Color(UiTokens.BLACK, 0.55 * alpha))
	var lines: Array[PackedVector2Array] = []
	match kind:
		OperationStep.Kind.DELIVER:
			lines = [_box(at, r * 0.85), PackedVector2Array([at + Vector2(-r * 0.45, -r * 0.2), at + Vector2(0, r * 0.3), at + Vector2(r * 0.45, -r * 0.2)])]
		OperationStep.Kind.MOVE:
			lines = [circle(at, r * 0.9)]
		OperationStep.Kind.ATTACK_MOVE:
			lines = [circle(at, r * 0.75)]
			for direction: Vector2 in [Vector2.LEFT, Vector2.RIGHT, Vector2.UP, Vector2.DOWN]:
				lines.append(PackedVector2Array([at + direction * r * 0.35, at + direction * r * 1.25]))
		OperationStep.Kind.SCOUT:
			lines = [PackedVector2Array([at + Vector2(0, -r), at + Vector2(r * 0.95, r * 0.7), at + Vector2(-r * 0.95, r * 0.7), at + Vector2(0, -r)])]
		OperationStep.Kind.CAPTURE:
			lines = [hexagon(at, r), hexagon(at, r * 0.45)]
		OperationStep.Kind.GUARD:
			lines = [PackedVector2Array([at + Vector2(0, -r), at + Vector2(r * 0.85, 0), at + Vector2(0, r), at + Vector2(-r * 0.85, 0), at + Vector2(0, -r)]),
				PackedVector2Array([at + Vector2(-r * 0.4, 0), at + Vector2(r * 0.4, 0)])]
		OperationStep.Kind.WAIT_GO:
			lines = [_box(at, r * 0.8), PackedVector2Array([at + Vector2(-r * 0.25, -r * 0.45), at + Vector2(-r * 0.25, r * 0.45)]),
				PackedVector2Array([at + Vector2(r * 0.25, -r * 0.45), at + Vector2(r * 0.25, r * 0.45)])]
		OperationStep.Kind.LAND:
			lines = [circle(at, r * 0.9), PackedVector2Array([at + Vector2(-r * 0.35, -r * 0.45), at + Vector2(-r * 0.35, r * 0.45)]),
				PackedVector2Array([at + Vector2(r * 0.35, -r * 0.45), at + Vector2(r * 0.35, r * 0.45)]),
				PackedVector2Array([at + Vector2(-r * 0.35, 0), at + Vector2(r * 0.35, 0)])]
	stroke(canvas, lines, color, width)


## Lines over a black edge.
static func stroke(canvas: CanvasItem, lines: Array[PackedVector2Array], color: Color, width: float) -> void:
	var edge := Color(UiTokens.BLACK, color.a)
	for line: PackedVector2Array in lines:
		canvas.draw_polyline(line, edge, width + EDGE * 2.0)
	for line: PackedVector2Array in lines:
		canvas.draw_polyline(line, color, width)


## The part of the segment inside `area`, as distances from `from` (start, end); the end is not past the start when
## none of it is. Anything repeated along a line must keep to this: a point just in front of the camera's plane lands
## hundreds of thousands of pixels away, and marks all the way to it run the renderer out of objects and hang the game.
static func on_screen_span(area: Rect2, from: Vector2, to: Vector2) -> Vector2:
	var length: float = from.distance_to(to)
	var enter: float = 0.0
	var leave: float = 1.0
	for axis: int in 2:
		var delta: float = to[axis] - from[axis]
		if is_zero_approx(delta):
			if from[axis] < area.position[axis] or from[axis] > area.end[axis]:
				return Vector2.ZERO
			continue
		var a: float = (area.position[axis] - from[axis]) / delta
		var b: float = (area.end[axis] - from[axis]) / delta
		enter = maxf(enter, minf(a, b))
		leave = minf(leave, maxf(a, b))
	return Vector2(enter, leave) * length if leave > enter else Vector2.ZERO


## A leg still to go: chevrons pointing from `from` to `to`, shifted along by `phase` pixels so they march.
static func chevrons(canvas: CanvasItem, from: Vector2, to: Vector2, color: Color, size: float, gap: float,
		phase: float, width: float, clear: float) -> void:
	var length: float = from.distance_to(to)
	if length <= clear * 2.0:
		return
	var along: Vector2 = (to - from) / length
	var side := Vector2(-along.y, along.x)
	var pitch: float = size + gap
	var span: Vector2 = on_screen_span(canvas.get_viewport_rect().grow(size + width + EDGE * 2.0), from, to)
	var lines: Array[PackedVector2Array] = []
	var t: float = clear + fposmod(phase, pitch)
	t += maxf(ceilf((span.x - t) / pitch), 0.0) * pitch
	var end: float = minf(length - clear, span.y)
	while t < end:
		var tip: Vector2 = from + along * t
		lines.append(PackedVector2Array([tip - along * size * 0.6 + side * size * 0.5, tip, tip - along * size * 0.6 - side * size * 0.5]))
		t += pitch
	stroke(canvas, lines, color, width)


## A leg already walked, or a tether: a plain dashed line.
static func dashes(canvas: CanvasItem, from: Vector2, to: Vector2, color: Color, dash: float, width: float) -> void:
	var length: float = from.distance_to(to)
	if length < 1.0:
		return
	var along: Vector2 = (to - from) / length
	var span: Vector2 = on_screen_span(canvas.get_viewport_rect().grow(width), from, to)
	var t: float = floorf(span.x / (dash * 2.0)) * dash * 2.0
	while t < span.y:
		canvas.draw_line(from + along * t, from + along * minf(t + dash, length), color, width)
		t += dash * 2.0


## Four corner brackets round `at`, turned by `angle`.
static func brackets(canvas: CanvasItem, at: Vector2, half: float, angle: float, color: Color, width: float) -> void:
	var lines: Array[PackedVector2Array] = []
	var arm: float = half * 0.55
	for k: int in 4:
		var corner: Vector2 = at + Vector2(half, half).rotated(angle + PI * 0.5 * k)
		var a: Vector2 = Vector2(-arm, 0.0).rotated(angle + PI * 0.5 * k)
		var b: Vector2 = Vector2(0.0, -arm).rotated(angle + PI * 0.5 * k)
		lines.append(PackedVector2Array([corner + a, corner, corner + b]))
	stroke(canvas, lines, color, width)


## Text on a filled box, centred on `at`. Returns the box.
static func tag(canvas: CanvasItem, font: Font, at: Vector2, text: String, font_size: int, ink: Color,
		fill: Color) -> Rect2:
	var text_size: Vector2 = font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size)
	var pad := Vector2(UiTokens.UNIT * 0.75, UiTokens.UNIT * 0.25)
	var box := Rect2(at - (text_size + pad * 2.0) * 0.5, text_size + pad * 2.0)
	canvas.draw_rect(box, fill)
	canvas.draw_string(font, Vector2(box.position.x + pad.x, box.position.y + pad.y + font.get_ascent(font_size)), text,
			HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, ink)
	return box


## Text with a black outline, its top centred on `at`.
static func caption(canvas: CanvasItem, font: Font, at: Vector2, text: String, font_size: int, ink: Color) -> void:
	var origin := Vector2(at.x - font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x * 0.5,
			at.y + font.get_ascent(font_size))
	canvas.draw_string_outline(font, origin, text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, 4, Color(UiTokens.BLACK, ink.a))
	canvas.draw_string(font, origin, text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, ink)


static func hexagon(at: Vector2, r: float) -> PackedVector2Array:
	var points := PackedVector2Array()
	for i: int in 7:
		points.append(at + Vector2.from_angle(TAU * float(i) / 6.0 + PI / 6.0) * r)
	return points


static func circle(at: Vector2, r: float, segments: int = 28) -> PackedVector2Array:
	var points := PackedVector2Array()
	for i: int in segments + 1:
		points.append(at + Vector2.from_angle(TAU * float(i) / float(segments)) * r)
	return points


static func _box(at: Vector2, r: float) -> PackedVector2Array:
	return PackedVector2Array([at + Vector2(-r, -r), at + Vector2(r, -r), at + Vector2(r, r), at + Vector2(-r, r), at + Vector2(-r, -r)])
