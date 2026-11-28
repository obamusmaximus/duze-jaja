class_name AiStrategy
extends RefCounted
## The AI commander's strategy layer (`docs/mechanics/ai.md`): scores each capture point as a goal (utility AI) and
## writes the score and its reason into the picture. Hold: an own point whose threat passes its own strength. Push: a
## point the team doesn't hold, next to one it does over the lattice (or the unlinked lagoon, by carryall), scored
## down by distance and estimated defence. Pure: reads the picture and `AiStats`, changes nothing else. Simulation.


## Scores every point. `cooldowns` is point index to the match time before which it isn't pushed again; `drop_ready`
## says squads are waiting aboard for a carryall drop (an unlinked point needs one).
static func score(picture: AiPicture, world: AiWorld, stats: AiStats, cooldowns: Dictionary, drop_ready: bool) -> void:
	for info: AiPicture.PointInfo in picture.points:
		info.hold_score = 0.0
		info.push_score = 0.0
		info.defence = info.threat
		if info.ours:
			_score_hold(info, stats)
		else:
			info.defence += stats.held_point_prior if info.owner != CapturePoint.NOBODY else stats.unknown_point_prior
			_score_push(picture, world, info, stats, cooldowns, drop_ready)


static func _score_hold(info: AiPicture.PointInfo, stats: AiStats) -> void:
	var danger: float = info.threat - info.own_strength * stats.hold_threshold
	if info.threat <= 0.0 or danger <= 0.0:
		info.hold_reason = "safe: threat %d, own %d" % [roundi(info.threat), roundi(info.own_strength)]
		return
	info.hold_score = danger * stats.hold_weight
	info.hold_reason = "threat %d over own %d" % [roundi(info.threat), roundi(info.own_strength)]


static func _score_push(picture: AiPicture, world: AiWorld, info: AiPicture.PointInfo, stats: AiStats,
		cooldowns: Dictionary, drop_ready: bool) -> void:
	if info.claimed_by != "":
		info.push_reason = "already taken on by %s" % info.claimed_by
		return
	var from: int = from_point(picture, world, info.index)
	var distance: float
	if info.linked:
		if from < 0:
			info.push_reason = "not next to our ground"
			return
		distance = AiWorld.flat_distance(picture.points[from].position, info.position)
	else:
		if not drop_ready:
			info.push_reason = "needs a carryall drop: no squad waiting aboard"
			return
		distance = AiWorld.flat_distance(world.home, info.position)
	if float(cooldowns.get(info.index, -1.0)) > picture.time:
		info.push_reason = "left alone for %ds" % ceili(float(cooldowns[info.index]) - picture.time)
		return
	info.push_score = stats.push_weight / (1.0 + distance / stats.push_distance_scale) \
			/ (1.0 + info.defence / stats.push_defence_scale)
	var origin: String = picture.points[from].name if from >= 0 else "the mothership"
	info.push_reason = "defence ~%d, %dm from %s" % [roundi(info.defence), roundi(distance), origin]


## The own point a push on `index` sets out from: its nearest own neighbour over the lattice, else -1.
static func from_point(picture: AiPicture, world: AiWorld, index: int) -> int:
	var best: int = -1
	var best_distance: float = INF
	for other: int in world.neighbours(index):
		var neighbour: AiPicture.PointInfo = picture.points[other]
		var distance: float = AiWorld.flat_distance(neighbour.position, picture.points[index].position)
		if neighbour.ours and distance < best_distance:
			best = other
			best_distance = distance
	return best


## The best push target's index, else -1.
static func best_push(picture: AiPicture) -> int:
	var best: int = -1
	for info: AiPicture.PointInfo in picture.points:
		if info.push_score > 0.0 and (best < 0 or info.push_score > picture.points[best].push_score):
			best = info.index
	return best
