class_name AiProduction
extends RefCounted
## The AI commander's production layer (`docs/mechanics/ai.md`): keeps up to `max_queued` jobs on its mothership's
## lines while the bank holds the next preset's cost above `bank_reserve`. Presets are picked at random by weight; the
## anti-air preset is built instead while the enemy air it knows of is a large share of the enemy it knows of, or while
## its own ground anti-air is under a baseline share of its ground strength. New squads wait aboard as free squads for
## the army layer. Orders only through the issuer. Simulation.

var _rng := RandomNumberGenerator.new()
## The preset picked and not yet afforded, so saving up isn't redrawn every think.
var _next: SquadStats


func _init(seed_value: int) -> void:
	_rng.seed = seed_value


func update(picture: AiPicture, world: AiWorld, stats: AiStats, journal: AiJournal) -> void:
	if _queued(world) >= stats.max_queued:
		return
	var air_threat: bool = stats.antiair_preset != null and picture.enemy_strength > 0.0 \
			and picture.enemy_air >= stats.air_threat_min and picture.enemy_air / picture.enemy_strength >= stats.air_threat_share
	var queued: Vector2 = _queued_ground(world)
	var ground: float = picture.own_ground + queued.x
	var air_share: float = (picture.own_antiair + queued.y) / ground if ground > 0.0 else 0.0
	var air_short: bool = stats.antiair_preset != null and ground > 0.0 and air_share < stats.antiair_base_share
	var anti_air: bool = air_threat or air_short
	if anti_air:
		_next = stats.antiair_preset
	elif _next == null or _next == stats.antiair_preset:
		_next = _pick(stats)
	if _next == null:
		return
	var spec: SquadSpec = _next.to_spec()
	if picture.bank - spec.cost() < stats.bank_reserve:
		return
	var why: String = "bank %d" % picture.bank
	if air_threat:
		why = "enemy air %d%% of %d known" % [roundi(100.0 * picture.enemy_air / picture.enemy_strength),
				roundi(picture.enemy_strength)]
	elif air_short:
		why = "own flak %d%% of ground" % roundi(100.0 * air_share)
	if world.issuer.issue(Order.produce(world.team, spec)):
		journal.add(picture.time, "produce", "BUILD %s for %d (%s)" % [spec.display_name, spec.cost(), why])
	else:
		journal.add(picture.time, "produce", "BUILD %s refused: drawing another" % spec.display_name)
	_next = null


func _queued(world: AiWorld) -> int:
	var total: int = 0
	for line: ProductionLine in world.production.lines_of(world.team):
		for job: ProductionLine.Job in line.jobs:
			if job.reinforce == null:
				total += 1
	return total


## Strength of the ground units still to build in queued jobs (x), and the part of it that is anti-air (y).
func _queued_ground(world: AiWorld) -> Vector2:
	var out := Vector2.ZERO
	for line: ProductionLine in world.production.lines_of(world.team):
		for job: ProductionLine.Job in line.jobs:
			if job.squadron:
				continue
			for i: int in range(job.built, job.types.size()):
				var strength: float = AiWorld.type_strength(job.types[i])
				out.x += strength
				if AiPicture.is_ground_antiair(job.types[i]):
					out.y += strength
	return out


func _pick(stats: AiStats) -> SquadStats:
	var total: float = 0.0
	for i: int in stats.presets.size():
		total += _weight(stats, i)
	if total <= 0.0:
		return null
	var roll: float = _rng.randf() * total
	for i: int in stats.presets.size():
		roll -= _weight(stats, i)
		if roll <= 0.0:
			return stats.presets[i]
	return stats.presets[stats.presets.size() - 1]


static func _weight(stats: AiStats, index: int) -> float:
	return maxf(stats.preset_weights[index], 0.0) if index < stats.preset_weights.size() else 1.0
