extends Control
## Debug: the AI overlay's panel (`ai_view.gd`): for each AI commander its opening, bank and think cost, its goals
## with state, strength and reason, every point's hold or push score and reason, how many squads have each role,
## and its latest decisions with match time. Drawn as text on a dark panel at the left edge.

const WIDTH: float = 640.0
const DECISIONS: int = 12
## Top of the panel, as a share of the screen height (clear of the top HUD band).
const TOP_SHARE: float = 0.2

var commanders: Array[AiCommander] = []

var _font: Font
var _size: int = UiTokens.TEXT_TOOL_SMALL
var _lines: Array[Array] = [] # [text, colour]


func _draw() -> void:
	_font = get_theme_default_font()
	_lines.clear()
	for ai: AiCommander in commanders:
		_describe(ai)
	if _lines.is_empty():
		_add("AI: no commander in this match (start a match trial)", UiTokens.MUTED)
	var pad: float = UiTokens.px(2)
	var step: float = _size * 1.25
	var origin := Vector2(UiTokens.px(UiTokens.SCREEN_MARGIN_UNITS), size.y * TOP_SHARE)
	var height: float = minf(step * _lines.size() + pad * 2.0, size.y - origin.y - pad)
	draw_rect(Rect2(origin, Vector2(WIDTH, height)), UiTokens.glass(UiTokens.BLACK))
	var at: Vector2 = origin + Vector2(pad, pad + _size)
	for line: Array in _lines:
		if at.y > origin.y + height:
			break
		draw_string(_font, at, _fit(String(line[0]), WIDTH - pad * 2.0), HORIZONTAL_ALIGNMENT_LEFT, -1.0, _size, line[1])
		at.y += step


func _describe(ai: AiCommander) -> void:
	var color: Color = UiTokens.team_color(ai.team)
	_add("AI COMMANDER  TEAM %d  %s%s" % [ai.team, ai.opening_name, "" if ai.stats.enabled else "  (OFF)"], color)
	if ai.picture == null:
		_add("  waiting to start", UiTokens.MUTED)
		return
	var picture: AiPicture = ai.picture
	_add("  t %ds  bank %d  think #%d  %.2f ms (max %.2f)" % [roundi(picture.time), picture.bank, ai.thinks,
			ai.think_usec / 1000.0, ai.think_usec_max / 1000.0], UiTokens.OFF_WHITE)
	_add("  strength own %d  enemy known %d (air %d)" % [roundi(picture.own_strength), roundi(picture.enemy_strength),
			roundi(picture.enemy_air)], UiTokens.OFF_WHITE)
	_add("  ground %d  flak %d (%d%%)" % [roundi(picture.own_ground), roundi(picture.own_antiair),
			roundi(100.0 * picture.own_antiair / maxf(picture.own_ground, 1.0))], UiTokens.OFF_WHITE)
	_add("GOALS", color)
	if ai.army.goals.is_empty():
		_add("  none", UiTokens.MUTED)
	for goal: AiGoal in ai.army.goals:
		_add("  %s %s  %s  %d/%d  score %d  %ds  sq %s" % [goal.kind_name(), goal.point_name, goal.state_name(),
				roundi(goal.have), roundi(goal.need), roundi(goal.score), roundi(picture.time - goal.state_since),
				",".join(Array(goal.squad_ids).map(func(id: int) -> String: return str(id)))], UiTokens.OFF_WHITE)
		_add("    " + goal.reason, UiTokens.MUTED)
	_add("POINTS", color)
	var best: int = AiStrategy.best_push(picture)
	for info: AiPicture.PointInfo in picture.points:
		var owner: String = "ours" if info.ours else ("enemy" if info.owner != CapturePoint.NOBODY else "?")
		var score: String = ("H %d" % roundi(info.hold_score)) if info.ours else ("P %d" % roundi(info.push_score))
		var why: String = info.hold_reason if info.ours else info.push_reason
		var tint: Color = color if info.index == best or info.hold_score > 0.0 else UiTokens.OFF_WHITE
		_add("  %-8s %-5s %-6s gar %d  %s" % [info.name, owner, score, info.garrison.size(), why], tint)
	var roles: PackedInt32Array = [0, 0, 0, 0]
	var aboard: int = 0
	for squad: AiPicture.SquadInfo in picture.squads.values():
		roles[squad.role] += 1
		aboard += 1 if squad.aboard else 0
	_add("SQUADS  free %d  busy %d  on goals %d  garrison %d  (aboard %d)" % [roles[0], roles[1], roles[2], roles[3],
			aboard], color)
	_add("DECISIONS", color)
	var entries: Array[AiJournal.Entry] = ai.journal.entries
	for i: int in range(maxi(entries.size() - DECISIONS, 0), entries.size()):
		_add("  %6.1f  %s" % [entries[i].time, entries[i].text], UiTokens.OFF_WHITE)


func _add(text: String, color: Color) -> void:
	_lines.append([text, color])


## `text` cut to fit `width`, with an ellipsis.
func _fit(text: String, width: float) -> String:
	if _font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1.0, _size).x <= width:
		return text
	var low: int = 0
	var high: int = text.length()
	while low < high:
		var mid: int = (low + high + 1) / 2
		if _font.get_string_size(text.left(mid) + "…", HORIZONTAL_ALIGNMENT_LEFT, -1.0, _size).x <= width:
			low = mid
		else:
			high = mid - 1
	return text.left(low) + "…"
