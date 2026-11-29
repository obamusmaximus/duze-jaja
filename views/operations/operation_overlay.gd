class_name OperationOverlay
extends Control
## Visual only: the operations map drawn over the bird's-eye view (`docs/mechanics/operations.md`, "The map"). Capture
## points as hexagons in their known owner's colour; every operation of the team as a route of step marks joined by
## legs (walked legs dashed, legs still to go marching chevrons in the next step's colour), its current step in
## turning brackets, tethers from its squads; the others faint (less so the selected units'), the picked one and the
## draft bright. While editing:
## the picked step ringed, insert handles and lengths on the legs, and a rubber band from the insert point to a ghost
## of the armed step at the cursor. With squads selected, a hovered point previews the quick operation.
## Re-projected every frame, so it sticks to the map while the camera moves.

const BADGE_GAP: float = 2.4

var _map: OperationMap
var _projector: StrategyProjector
var _team: int = 0
var _layout := RouteLayout.new()
var _font: Font
var _wide: Font
var _clock: float = 0.0


func setup(map: OperationMap, projector: StrategyProjector, team: int) -> void:
	_map = map
	_projector = projector
	_team = team
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_font = UiThemeBuilder.face(UiTokens.FACE_CONDENSED)
	_wide = UiThemeBuilder.face(UiTokens.FACE_WIDE)


func _process(delta: float) -> void:
	if visible:
		_clock += delta
		queue_redraw()


func _draw() -> void:
	var stats: OperationMapStats = _map.stats
	var planner: OperationPlanner = _map.planner
	_draw_points(stats)
	var book: OperationBook = _map.book
	var editing: bool = planner.is_editing()
	var chosen: PackedInt32Array = _map.selected_squads()
	for operation: Operation in book.operations_of(_team):
		if editing and operation.id == planner.draft.id:
			continue
		var bright: bool = not editing and operation.id == planner.picked_id
		var step: int = operation.step if book.runs() else -1
		var alpha: float = stats.ghost_alpha
		if bright:
			alpha = 1.0
		elif _has_any(operation, chosen):
			alpha = stats.selected_alpha
		_draw_route(stats, operation.steps, step, operation.squad_ids(), alpha, operation.name,
				book.state_text(operation), bright)
	if editing:
		var draft: OperationDraft = planner.draft
		var live: Operation = book.get_operation(draft.id) if book.runs() and draft.id != 0 else null
		var current: int = live.step if live != null and live.step < draft.steps.size() else -1
		_draw_route(stats, draft.steps, current, draft.squad_ids, 1.0,
				draft.name if draft.name != "" else "NEW OPERATION", "PLANNING", true)
		_draw_editing(stats, draft)
	else:
		_draw_quick(stats)


## Capture points: a hexagon in the known owner's colour, the name under it, a ring of the team's own capture.
func _draw_points(stats: OperationMapStats) -> void:
	var captures: CapturePoints = _map.captures()
	var r: float = stats.point_radius_px
	for i: int in captures.points.size():
		var point: CapturePoint = captures.points[i]
		var at: Vector2 = _projector.to_screen(get_viewport(), point.position)
		# Far off screen, the hexagon's corners round into each other and its fill fails to triangulate.
		if not at.is_finite() or not get_viewport_rect().grow(r * 8.0).has_point(at):
			continue
		var owner: int = point.owner_known_to(_team)
		var color: Color = UiTokens.team_color(owner) if owner != CapturePoint.NOBODY else UiTokens.CONCRETE
		draw_colored_polygon(OperationGlyphs.hexagon(at, r), Color(color, 0.35))
		var lines: Array[PackedVector2Array] = [OperationGlyphs.hexagon(at, r)]
		OperationGlyphs.stroke(self, lines, UiTokens.OFF_WHITE if i == _map.hover_point else color, 2.0)
		if point.capturer == _team and point.progress > 0.0:
			draw_arc(at, r * 1.45, -PI * 0.5, -PI * 0.5 + TAU * point.progress, 32, UiTokens.team_color(_team), 3.0)
		OperationGlyphs.caption(self, _font, at + Vector2(0.0, r * 1.2), point.name.to_upper(), UiTokens.TEXT_SMALL / 2,
				UiTokens.OFF_WHITE)


## One operation's route. `current` is the step it is on (-1: none yet, a draft).
func _draw_route(stats: OperationMapStats, steps: Array[OperationStep], current: int, squads: PackedInt32Array,
		alpha: float, title: String, state: String, bright: bool) -> void:
	var r: float = stats.node_radius_px
	_layout.build(steps, get_viewport(), _projector, r * BADGE_GAP)
	if _layout.size() == 0:
		return
	var target: int = clampi(current, 0, steps.size() - 1)
	var target_at: Vector2 = _layout.points[target]
	# Tethers from each squad to where the operation is now.
	for squad_id: int in squads:
		var spot: Vector3 = _map.squad_spot(squad_id)
		var from: Vector2 = _projector.to_screen(get_viewport(), spot) if spot.is_finite() else Vector2.INF
		if from.is_finite() and target_at.is_finite():
			OperationGlyphs.dashes(self, from, target_at, Color(UiTokens.BONE, 0.6 * alpha), 4.0, 1.5)
	var phase: float = _clock * stats.march_speed
	for leg: int in _layout.legs.size():
		var a: Vector2 = _layout.leg_from[leg]
		var b: Vector2 = _layout.leg_to[leg]
		if not (a.is_finite() and b.is_finite()):
			continue
		var into: int = _layout.legs[leg]
		if current >= 0 and into <= current - 1:
			OperationGlyphs.dashes(self, a, b, Color(UiTokens.CONCRETE, 0.8 * alpha), 6.0, 2.0)
		else:
			var color := Color(OperationGlyphs.kind_color(steps[into].kind), alpha)
			OperationGlyphs.chevrons(self, a, b, color, stats.chevron_px, stats.chevron_gap_px, phase, stats.line_width, r * 1.3)
		if bright and a.distance_to(b) >= stats.leg_label_min_px:
			OperationGlyphs.caption(self, _font, _layout.leg_middle(leg) + Vector2(0.0, stats.insert_radius_px * 1.3),
					_distance_text(_layout.leg_metres[leg]), UiTokens.TEXT_SMALL / 2, Color(UiTokens.CONCRETE, alpha))
	var font_size: int = UiTokens.TEXT_SMALL / 2
	for i: int in steps.size():
		var at: Vector2 = _layout.points[i]
		if not at.is_finite():
			continue
		var done: bool = current >= 0 and i < current
		OperationGlyphs.step_mark(self, at, steps[i].kind, r, stats.line_width, alpha * (0.45 if done else 1.0))
		if bright:
			OperationGlyphs.tag(self, _font, at + Vector2(r * 1.25, -r * 1.25), "%02d" % (i + 1), font_size,
					UiTokens.BLACK, Color(OperationGlyphs.kind_color(steps[i].kind), 0.45 if done else 1.0))
			if _layout.spotted[i]: # Under the point's own name when it stands on one.
				var below: float = r * 1.35 + (font_size * 1.15 if _on_point(steps[i]) else 0.0)
				OperationGlyphs.caption(self, _font, at + Vector2(0.0, below), OperationGlyphs.kind_label(steps[i].kind),
						font_size, Color(OperationGlyphs.kind_color(steps[i].kind), 0.5 if done else 1.0))
	if current >= 0 and current < steps.size() and _layout.points[current].is_finite():
		var at: Vector2 = _layout.points[current]
		OperationGlyphs.brackets(self, at, r * 1.75, _clock * TAU * stats.current_spin,
				Color(OperationGlyphs.kind_color(steps[current].kind), alpha), 2.5)
		if state == "AWAITING GO" and fmod(_clock * stats.blink_hz, 1.0) < 0.6:
			OperationGlyphs.tag(self, _font, at + Vector2(0.0, -r * 3.0), "AWAITING GO", font_size, UiTokens.BLACK,
					Color(UiTokens.ORANGE, alpha))
	_draw_title(stats, title, state, alpha)


## The name and state over the first step that is on screen.
func _draw_title(stats: OperationMapStats, title: String, state: String, alpha: float) -> void:
	for i: int in _layout.size():
		var at: Vector2 = _layout.points[i]
		if not at.is_finite():
			continue
		var top: Vector2 = at + Vector2(0.0, -stats.node_radius_px * 4.6)
		var font_size: int = UiTokens.TEXT_SMALL / 2
		var name_box: Rect2 = OperationGlyphs.tag(self, _wide, top, title.to_upper(), font_size, Color(UiTokens.BLACK, alpha),
				Color(UiTokens.BONE, alpha))
		OperationGlyphs.tag(self, _font, Vector2(name_box.get_center().x, name_box.end.y + font_size * 0.7), state,
				font_size, Color(UiTokens.OFF_WHITE, alpha), UiTokens.glass(Color(UiTokens.BLACK, alpha)))
		draw_line(Vector2(at.x, name_box.end.y + font_size * 1.3), at + Vector2(0.0, -stats.node_radius_px * 1.3),
				Color(UiTokens.BONE, alpha * 0.8), 1.5)
		return


## The picked and hovered step, the insert handles, and the armed step following the cursor.
func _draw_editing(stats: OperationMapStats, draft: OperationDraft) -> void:
	var planner: OperationPlanner = _map.planner
	var r: float = stats.node_radius_px
	_layout.build(draft.steps, get_viewport(), _projector, r * BADGE_GAP)
	for leg: int in _layout.legs.size():
		var a: Vector2 = _layout.leg_from[leg]
		var b: Vector2 = _layout.leg_to[leg]
		if not (a.is_finite() and b.is_finite()) or a.distance_to(b) < stats.leg_label_min_px:
			continue
		var middle: Vector2 = _layout.leg_middle(leg)
		var hot: bool = leg == _map.hover_leg
		var size: float = stats.insert_radius_px
		draw_circle(middle, size, UiTokens.GREEN if hot else UiTokens.BLACK)
		var plus: Array[PackedVector2Array] = [PackedVector2Array([middle + Vector2(-size * 0.55, 0), middle + Vector2(size * 0.55, 0)]),
			PackedVector2Array([middle + Vector2(0, -size * 0.55), middle + Vector2(0, size * 0.55)])]
		for line: PackedVector2Array in plus:
			draw_polyline(line, UiTokens.BLACK if hot else UiTokens.OFF_WHITE, 2.0)
		draw_arc(middle, size, 0.0, TAU, 20, UiTokens.OFF_WHITE, 1.5)
	if planner.picked_step >= 0 and planner.picked_step < _layout.size() and _layout.points[planner.picked_step].is_finite():
		draw_arc(_layout.points[planner.picked_step], r * 1.55, 0.0, TAU, 32, UiTokens.OFF_WHITE, 2.5)
	if _map.hover_step >= 0 and _map.hover_step < _layout.size() and _layout.points[_map.hover_step].is_finite():
		draw_arc(_layout.points[_map.hover_step], r * 1.55, 0.0, TAU, 32, Color(UiTokens.OFF_WHITE, 0.5), 1.5)
	if get_viewport().gui_get_hovered_control() != null or _map.hover_step >= 0 or _map.hover_leg >= 0:
		return
	if not OperationStep.has_spot(planner.armed):
		return
	var cursor: Vector2 = get_viewport().get_mouse_position()
	if _map.hover_point >= 0:
		cursor = _projector.to_screen(get_viewport(), _map.captures().points[_map.hover_point].position)
	elif planner.armed == OperationStep.Kind.CAPTURE:
		OperationGlyphs.caption(self, _font, cursor + Vector2(0.0, r * 1.5), "PICK A CAPTURE POINT", UiTokens.TEXT_SMALL / 2,
				UiTokens.ORANGE)
		return
	var anchor: Vector3 = draft.spot_of(planner.insert_index() - 1)
	var from: Vector2 = _projector.to_screen(get_viewport(), anchor) if anchor.is_finite() else Vector2.INF
	var ghost := Color(OperationGlyphs.kind_color(planner.armed), 0.6)
	if from.is_finite():
		OperationGlyphs.dashes(self, from, cursor, ghost, 5.0, 1.5)
	OperationGlyphs.step_mark(self, cursor, planner.armed, r, stats.line_width, 0.6)


## With squads selected and a capture point hovered: what a click would plan.
func _draw_quick(stats: OperationMapStats) -> void:
	if _map.hover_point < 0:
		return
	var squads: PackedInt32Array = _map.selected_squads()
	if squads.is_empty():
		return
	var point: CapturePoint = _map.captures().points[_map.hover_point]
	var at: Vector2 = _projector.to_screen(get_viewport(), point.position)
	if not at.is_finite():
		return
	var phase: float = _clock * stats.march_speed
	for squad_id: int in squads:
		var spot: Vector3 = _map.squad_spot(squad_id)
		var from: Vector2 = _projector.to_screen(get_viewport(), spot) if spot.is_finite() else Vector2.INF
		if from.is_finite():
			OperationGlyphs.chevrons(self, from, at, Color(UiTokens.CYAN, 0.8), stats.chevron_px, stats.chevron_gap_px,
					phase, stats.line_width, stats.node_radius_px * 1.3)
	OperationGlyphs.brackets(self, at, stats.point_radius_px * 1.9, _clock * TAU * stats.current_spin, UiTokens.CYAN, 2.5)
	OperationGlyphs.tag(self, _font, at + Vector2(0.0, -stats.point_radius_px * 3.4), "TAKE %s" % point.name.to_upper(),
			UiTokens.TEXT_SMALL / 2, UiTokens.BLACK, UiTokens.CYAN)
	OperationGlyphs.caption(self, _font, at + Vector2(0.0, stats.point_radius_px * 2.6), "DELIVER · CAPTURE · GUARD",
			UiTokens.TEXT_SMALL / 2, UiTokens.CYAN)


func _on_point(step: OperationStep) -> bool:
	for point: CapturePoint in _map.captures().points:
		if Vector2(point.position.x - step.position.x, point.position.z - step.position.z).length() < 1.0:
			return true
	return false


static func _has_any(operation: Operation, squad_ids: PackedInt32Array) -> bool:
	for squad_id: int in squad_ids:
		if operation.slots.has(squad_id):
			return true
	return false


static func _distance_text(metres: float) -> String:
	return "%.1f KM" % (metres / 1000.0) if metres >= 1000.0 else "%d M" % int(round(metres / 10.0) * 10.0)
