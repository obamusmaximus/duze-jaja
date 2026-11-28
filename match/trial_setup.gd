class_name TrialSetup
extends Node
## Starts a match trial on a battlefield level (`match.md`): the trial, a timed preparation for the player first (none
## with no `MatchStats.prep_time`), then every team's opening, the AI commanders (every team but the player's, or all
## with `MatchTrial.ai_everywhere`) and the rules that say who has won. The level adds it when a trial was asked for.

var _match_stats: MatchStats = preload("res://tuning/match_default.tres")
var _economy_stats: EconomyStats = preload("res://tuning/economy_default.tres")
var _ai_stats: AiStats = preload("res://tuning/ai_default.tres")
var _level: BattlefieldLevel


func start(level: BattlefieldLevel) -> void:
	_level = level
	var trial := MatchTrial.new()
	trial.name = "MatchTrial"
	level.add_child(trial)
	trial.setup(level.units, level.economy, level.squads, level.fleet, level.operations, level.heights, _match_stats)
	for node: Node in get_tree().get_nodes_in_group(&"motherships"):
		var ship := node as Mothership
		trial.add_team(ship.team, ship, level.production.helipads_of(ship.team))
	level.issuer.trial = trial
	level.trial = trial
	var plans: Array[OpeningPlan] = level.trial_plans()
	if _match_stats.prep_time <= 0.0:
		_open(plans[MatchLevel.PLAYER_TEAM])
		return
	var preparation := Preparation.new()
	preparation.name = "Preparation"
	level.add_child(preparation)
	preparation.confirmed.connect(_open)
	preparation.setup(MatchLevel.PLAYER_TEAM, trial, _match_stats, _economy_stats, level.hud, level.views,
			level.strategy_control, level.heights, plans[MatchLevel.PLAYER_TEAM], level.scene_file_path,
			level.mothership_of(MatchLevel.PLAYER_TEAM).global_position)


## The match begins: every team's opening, ordered at once (the player's as given, an AI's its pick), and the rules.
func _open(player_plan: OpeningPlan) -> void:
	var rules := MatchRules.new()
	rules.name = "MatchRules"
	_level.add_child(rules)
	rules.setup(_level.captures)
	_level.rules = rules
	var banner := MatchBanner.new()
	banner.name = "MatchBanner"
	_level.add_child(banner)
	banner.setup(rules, MatchLevel.PLAYER_TEAM)
	var plans: Array[OpeningPlan] = _level.trial_plans()
	for team: int in plans.size():
		var plan: OpeningPlan = player_plan if team == MatchLevel.PLAYER_TEAM else plans[team]
		var ai: AiCommander = _make_ai(team) if _is_ai(team) else null
		if ai != null:
			plan = AiCommander.pick_opening(_level.ai_openings(team), _ai_stats, ai.seed_value)
		_level.issuer.issue(Order.opening(team, plan))
		if ai != null:
			ai.begin(plan.name)


func _is_ai(team: int) -> bool:
	return team != MatchLevel.PLAYER_TEAM or MatchTrial.ai_everywhere


func _make_ai(team: int) -> AiCommander:
	var world := AiWorld.new()
	world.team = team
	world.registry = _level.units
	world.issuer = _level.issuer
	world.squads = _level.squads
	world.operations = _level.operations
	world.captures = _level.captures
	world.economy = _level.economy
	world.production = _level.production
	world.vision = _level.vision
	world.plan = _level.level_plan
	world.home = _level.mothership_of(team).global_position
	var ai := AiCommander.new()
	ai.name = "AiCommander%d" % team
	_level.add_child(ai)
	ai.setup(world, _ai_stats, randi())
	_level.ai_commanders[team] = ai
	return ai
