class_name AiCommander
extends Node
## An AI commander playing one team (`docs/mechanics/ai.md`). Every `think_interval` on the fixed tick it rebuilds
## its picture (`AiPicture`, from its team's side and vision only), scores goals (`AiStrategy`), works them through
## operations (`AiArmy`) and spends the bank (`AiProduction`). It changes the match only with orders through the
## `CommandIssuer`, as a player does. Its decisions go to its journal and the playtest log. Simulation: add it to the
## tree, `setup`, then `begin` once its opening is ordered. Group `ai_commanders`. A playtest probe (event `ai_decision`).

signal playtest_event(event: StringName, data: Dictionary)

var team: int = 0
var stats: AiStats
var world: AiWorld
## The opening plan it played.
var opening_name: String = ""
## The latest picture, scored (null before the first think).
var picture: AiPicture
var army := AiArmy.new()
var escorts := AiEscorts.new()
var production: AiProduction
var journal := AiJournal.new()
## Thinks so far.
var thinks: int = 0
## How long the last think took, and the longest so far (microseconds).
var think_usec: int = 0
var think_usec_max: int = 0
## Seeds its random picks (opening, presets).
var seed_value: int = 0

## Match seconds since `begin`; below zero before it.
var _time: float = -1.0
var _wait: float = 0.0


func setup(ai_world: AiWorld, ai_stats: AiStats, seed_number: int) -> void:
	world = ai_world
	team = ai_world.team
	stats = ai_stats
	seed_value = seed_number
	production = AiProduction.new(seed_number)
	journal.added.connect(_on_decision)
	add_to_group(&"ai_commanders")
	add_to_group(&"playtest_probe")
	process_physics_priority = -70 # After the operation runner, so it reads this tick's steps.


## Starts thinking, `start_delay` from now.
func begin(opening: String) -> void:
	opening_name = opening
	_time = 0.0
	_wait = stats.start_delay
	journal.add(0.0, "opening", "OPENING %s for team %d" % [opening, team])


## The opening it plays from `plans`: by `opening_pick` (1 and up), else drawn with `seed_number`.
static func pick_opening(plans: Array[OpeningPlan], ai_stats: AiStats, seed_number: int) -> OpeningPlan:
	if ai_stats.opening_pick > 0:
		return plans[(ai_stats.opening_pick - 1) % plans.size()]
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_number
	return plans[rng.randi_range(0, plans.size() - 1)]


func is_running() -> bool:
	return _time >= 0.0 and stats.enabled


func _physics_process(delta: float) -> void:
	if _time < 0.0:
		return
	_time += delta
	_wait -= delta
	if _wait > 0.0 or not stats.enabled:
		return
	_wait = stats.think_interval
	think()


## One decision round.
func think() -> void:
	thinks += 1
	var started: int = Time.get_ticks_usec()
	var next := AiPicture.new()
	next.rebuild(world, stats, maxf(_time, 0.0), army.goal_ops())
	AiStrategy.score(next, world, stats, army.cooldowns, _drop_ready(next))
	picture = next
	army.update(next, world, stats, journal)
	escorts.update(army, next, world, journal)
	production.update(next, world, stats, journal)
	think_usec = Time.get_ticks_usec() - started
	think_usec_max = maxi(think_usec_max, think_usec)


## A free squad waits aboard, for a carryall drop on an unlinked point.
static func _drop_ready(seen: AiPicture) -> bool:
	for squad: AiPicture.SquadInfo in seen.squads.values():
		if squad.aboard and not squad.squadron and squad.role == AiPicture.Role.FREE and squad.strength > 0.0:
			return true
	return false


func _on_decision(entry: AiJournal.Entry) -> void:
	playtest_event.emit(&"ai_decision", {"team": team, "t": snappedf(entry.time, 0.1), "what": entry.what,
			"text": entry.text})


func playtest_snapshot() -> Dictionary:
	var goals: Array = army.goals.map(func(goal: AiGoal) -> Dictionary: return goal.to_dict())
	return {"team": team, "running": is_running(), "thinks": thinks, "think_usec": think_usec,
			"bank": picture.bank if picture != null else 0, "goals": goals}
