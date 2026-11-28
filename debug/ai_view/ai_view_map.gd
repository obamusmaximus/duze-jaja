extends Control
## Debug: the AI overlay's map layer (`ai_view.gd`): draws each AI commander's picture, goals, squads, contacts and
## recent orders over the 3D view, projected through the current camera. Colours from `UiTokens`, the team's colour
## for its own marks.

## Sizes on screen (pixels) and how long an order's arrow fades (seconds).
const RING_SIDES: int = 40
const BAR_WIDTH: float = 70.0
const BAR_HEIGHT: float = 4.0
const BAR_FULL: float = 1500.0
const SQUAD_SIZE: float = 7.0
const CONTACT_SIZE: float = 4.0
const MOVE_FADE: float = 30.0
const DASH: float = 10.0

var commanders: Array[AiCommander] = []

var _camera: Camera3D
var _font: Font
var _size: int = UiTokens.TEXT_TOOL_SMALL


func _draw() -> void:
	_camera = get_viewport().get_camera_3d()
	if _camera == null:
		return
	_font = get_theme_default_font()
	for ai: AiCommander in commanders:
		if ai.picture == null:
			continue
		var color: Color = UiTokens.team_color(ai.team)
		_draw_contacts(ai)
		_draw_points(ai, color)
		_draw_goals(ai, color)
		_draw_squads(ai, color)
		_draw_moves(ai, color)


## The contacts the AI reads: a diamond per known enemy, a small cross per last-known record (fading with its weight).
func _draw_contacts(ai: AiCommander) -> void:
	var seen: TeamVision = ai.world.vision.of_team(ai.team)
	for id: int in seen.contacts:
		var contact: VisionContact = seen.contacts[id]
		var at: Variant = _screen(contact.position)
		if at != null and contact.known:
			_diamond(at, CONTACT_SIZE, Color(UiTokens.ORANGE, 0.9))
	for id: int in seen.memory:
		var record: LastKnown = seen.memory[id]
		var weight: float = 1.0 - (ai.world.vision.time - record.time) / ai.stats.memory_fade
		var at: Variant = _screen(record.position)
		if at != null and weight > 0.0:
			var arm := Vector2(CONTACT_SIZE, CONTACT_SIZE)
			var tint := Color(UiTokens.ORANGE, 0.25 + 0.4 * weight)
			draw_line(at - arm, at + arm, tint, 1.0)
			draw_line(at + Vector2(-arm.x, arm.y), at + Vector2(arm.x, -arm.y), tint, 1.0)


## Each point: a ring in its owner's colour as the AI knows it, own and threat bars, scores.
func _draw_points(ai: AiCommander, color: Color) -> void:
	var best: int = AiStrategy.best_push(ai.picture)
	var zone: float = ai.world.captures.stats.zone_radius()
	for info: AiPicture.PointInfo in ai.picture.points:
		var owner: Color = UiTokens.team_color(info.owner) if info.owner != CapturePoint.NOBODY else UiTokens.MUTED
		_ring(info.position, zone, Color(owner, 0.7), 1.5)
		_ring(info.position, ai.stats.threat_radius, Color(UiTokens.ORANGE, 0.12 + minf(info.threat / BAR_FULL, 0.5)), 1.0)
		var at: Variant = _screen(info.position)
		if at == null:
			continue
		var top: Vector2 = at + Vector2(-BAR_WIDTH * 0.5, _size * 1.2)
		_bar(top, info.own_strength, color)
		_bar(top + Vector2(0.0, BAR_HEIGHT + 2.0), info.threat, UiTokens.ORANGE)
		var line: Vector2 = top + Vector2(0.0, BAR_HEIGHT * 2.0 + 4.0 + _size)
		_text(line, "own %d  thr %d  def %d" % [roundi(info.own_strength), roundi(info.threat), roundi(info.defence)],
				UiTokens.OFF_WHITE)
		var scores: String = ("HOLD %d" % roundi(info.hold_score)) if info.ours else ("PUSH %d" % roundi(info.push_score))
		var hot: bool = info.hold_score > 0.0 or info.index == best
		_text(line + Vector2(0.0, _size * 1.1), scores, color if hot else UiTokens.MUTED)
		if info.index == best:
			_text(line + Vector2(0.0, _size * 2.2), info.push_reason, UiTokens.MUTED)


## Goals: a push's way (from point, staging spot, target) with its gather ring; a hold's double ring.
func _draw_goals(ai: AiCommander, color: Color) -> void:
	for goal: AiGoal in ai.army.goals:
		var target: AiPicture.PointInfo = ai.picture.points[goal.point]
		var share: float = clampf(goal.have / maxf(goal.need, 1.0), 0.0, 1.0)
		if goal.kind == AiGoal.Kind.HOLD:
			var zone: float = ai.world.captures.stats.zone_radius()
			_ring(target.position, zone * 1.5, color, 3.0)
			_ring(target.position, zone * 1.7, Color(color, 0.5), 1.5)
			var at: Variant = _screen(target.position)
			if at != null:
				_text(at + Vector2(-BAR_WIDTH * 0.5, -_size * 1.6), "HOLD %d/%d" % [roundi(goal.have), roundi(goal.need)], color)
			continue
		if goal.from_point >= 0:
			_dashed(ai.picture.points[goal.from_point].position, goal.staging, Color(color, 0.6), 2.0)
			_ring(goal.staging, ai.stats.gather_radius, Color(color, 0.8), 2.0)
		var attacking: bool = goal.state == AiGoal.State.ATTACK
		_arrow(goal.staging, target.position, Color(color, 1.0 if attacking else 0.45), 4.0 if attacking else 2.0)
		var spot: Variant = _screen(goal.staging)
		if spot == null:
			continue
		var radius: float = 26.0
		draw_arc(spot, radius, -PI * 0.5, -PI * 0.5 + TAU * share, 32, color, 4.0)
		draw_arc(spot, radius, 0.0, TAU, 32, Color(color, 0.25), 1.0)
		var label: String = "PUSH %s %s %d/%d  %ds" % [goal.point_name, goal.state_name(), roundi(goal.have),
				roundi(goal.need), roundi(ai.picture.time - goal.state_since)]
		_text(spot + Vector2(radius + 6.0, 0.0), label, color)


## Squads: a square in its role's colour with its tag; committed ones are tied to their goal. Squads waiting aboard
## at the mothership are counted there instead.
func _draw_squads(ai: AiCommander, color: Color) -> void:
	var aboard: int = 0
	for squad: AiPicture.SquadInfo in ai.picture.squads.values():
		if squad.aboard and AiWorld.flat_distance(squad.position, ai.world.home) < ai.stats.own_radius:
			aboard += 1
			continue
		var at: Variant = _screen(squad.position)
		if at == null:
			continue
		var tint: Color = _role_color(squad.role, color)
		if squad.role == AiPicture.Role.COMMITTED:
			var goal: AiGoal = _goal(ai, squad.goal_id)
			if goal != null:
				_dashed(squad.position, goal.staging, Color(tint, 0.35), 1.0)
		var box := Rect2(at - Vector2.ONE * SQUAD_SIZE * 0.5, Vector2.ONE * SQUAD_SIZE)
		if squad.squadron:
			_diamond(at, SQUAD_SIZE * 0.7, tint)
		else:
			draw_rect(box, tint)
		draw_rect(box.grow(2.0), UiTokens.BLACK, false, 1.0)
		_text(at + Vector2(SQUAD_SIZE, _size * 0.35), "%d %s %d" % [squad.id, _role_letter(squad.role),
				roundi(squad.strength)], tint)
	if aboard > 0:
		var home: Variant = _screen(ai.world.home)
		if home != null:
			_text(home, "%d SQUADS ABOARD" % aboard, color)


## The last `MOVE_FADE` seconds of orders that sent squads somewhere, as fading arrows with their kind.
func _draw_moves(ai: AiCommander, color: Color) -> void:
	for entry: AiJournal.Entry in ai.journal.entries:
		var age: float = ai.picture.time - entry.time
		if not entry.has_move() or age > MOVE_FADE:
			continue
		var alpha: float = 1.0 - age / MOVE_FADE
		_arrow(entry.from, entry.to, Color(UiTokens.OFF_WHITE, alpha), 2.0)
		var middle: Variant = _screen(entry.from.lerp(entry.to, 0.5))
		if middle != null:
			_text(middle, entry.what.to_upper(), Color(color, alpha))


static func _role_color(role: AiPicture.Role, color: Color) -> Color:
	match role:
		AiPicture.Role.FREE:
			return UiTokens.OFF_WHITE
		AiPicture.Role.BUSY:
			return UiTokens.MUTED
		AiPicture.Role.GARRISON:
			return UiTokens.GREEN
	return color


static func _role_letter(role: AiPicture.Role) -> String:
	return ["FREE", "BUSY", "GOAL", "GARR"][role]


static func _goal(ai: AiCommander, id: int) -> AiGoal:
	for goal: AiGoal in ai.army.goals:
		if goal.id == id:
			return goal
	return null


## Screen point of a world point, or null behind the camera or off the view by far.
func _screen(at: Vector3) -> Variant:
	if _camera.is_position_behind(at):
		return null
	var point: Vector2 = _camera.unproject_position(at)
	if not get_viewport_rect().grow(get_viewport_rect().size.x).has_point(point):
		return null
	return point


func _ring(center: Vector3, radius: float, color: Color, width: float) -> void:
	var line := PackedVector2Array()
	for i: int in RING_SIDES + 1:
		var angle: float = TAU * float(i) / RING_SIDES
		var at: Variant = _screen(center + Vector3(cos(angle), 0.0, sin(angle)) * radius)
		if at == null:
			return
		line.append(at)
	draw_polyline(line, color, width, true)


func _dashed(from: Vector3, to: Vector3, color: Color, width: float) -> void:
	var a: Variant = _screen(from)
	var b: Variant = _screen(to)
	if a != null and b != null:
		draw_dashed_line(a, b, color, width, DASH)


func _arrow(from: Vector3, to: Vector3, color: Color, width: float) -> void:
	var a: Variant = _screen(from)
	var b: Variant = _screen(to)
	if a == null or b == null or (a as Vector2).distance_to(b) < 4.0:
		return
	draw_line(a, b, color, width, true)
	var back: Vector2 = ((a as Vector2) - (b as Vector2)).normalized() * (8.0 + width * 2.0)
	draw_line(b, b + back.rotated(0.45), color, width, true)
	draw_line(b, b + back.rotated(-0.45), color, width, true)


func _diamond(at: Vector2, size: float, color: Color) -> void:
	draw_colored_polygon(PackedVector2Array([at + Vector2(0.0, -size), at + Vector2(size, 0.0),
			at + Vector2(0.0, size), at + Vector2(-size, 0.0)]), color)


func _bar(at: Vector2, strength: float, color: Color) -> void:
	draw_rect(Rect2(at, Vector2(BAR_WIDTH, BAR_HEIGHT)), Color(UiTokens.BLACK, 0.6))
	draw_rect(Rect2(at, Vector2(BAR_WIDTH * clampf(strength / BAR_FULL, 0.0, 1.0), BAR_HEIGHT)), color)


## Text with a dark edge, so it reads over any ground.
func _text(at: Vector2, text: String, color: Color) -> void:
	draw_string_outline(_font, at, text, HORIZONTAL_ALIGNMENT_LEFT, -1.0, _size, 4, UiTokens.HUD_EDGE)
	draw_string(_font, at, text, HORIZONTAL_ALIGNMENT_LEFT, -1.0, _size, color)
