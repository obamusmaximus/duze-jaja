class_name Preparation
extends Node
## A match trial's preparation phase on the player's side (`docs/mechanics/match.md`, "Preparation"): phase one
## composes the squads (`PrepSquadScreen`), phase two plans their operations on the strategy view's operations map.
## READY, or the `MatchTrial` timer running out, hands over the finished `OpeningPlan` and puts the match's own HUD
## and map back. A view: it changes the match only through what `confirmed` leads to.

enum Phase { SQUADS, MAP }

## The plan to open with. The preparation is gone after this.
signal confirmed(plan: OpeningPlan)
signal phase_changed

## Loaded when used: its modules name this class, so a preload would be a cycle.
const LAYOUT_PATH: String = "res://ui/hud/layouts/prep.tres"

var plan: PrepPlan
var book: PlanOperationBook
var phase: Phase = Phase.SQUADS

var _planner := OperationPlanner.new()
var _trial: MatchTrial
var _hud: Hud
var _views: ViewSwitcher
var _strategy: StrategyControl
var _frame: HudFrame
var _screen: PrepSquadScreen
var _level_key: String = ""
var _done: bool = false


## `fallback` fills the plan in when no opening has been played on this level yet. `home` is the team's mothership.
func setup(team: int, trial: MatchTrial, match_stats: MatchStats, economy_stats: EconomyStats, hud: Hud,
		views: ViewSwitcher, strategy: StrategyControl, heights: TerrainHeights, fallback: OpeningPlan,
		level_key: String, home: Vector3) -> void:
	_trial = trial
	_hud = hud
	_views = views
	_strategy = strategy
	_level_key = level_key
	plan = PrepPlan.new(team, match_stats, economy_stats, CarryallFleet.carryall_type().cargo.volume)
	var start: OpeningPlan = PrepStore.last_plan(level_key)
	if start == null:
		start = fallback
	_ground(start, heights)
	plan.load_opening(start)
	book = PlanOperationBook.new(plan, home)
	_strategy.operation_map().use(book, _planner)
	_views.switch_to(ViewSwitcher.View.BIRDS_EYE, Vector2.ZERO)
	_views.locked = true
	_frame = _hud.add_preparation(load(LAYOUT_PATH) as HudLayout, self, book, _planner)
	_hud.show_mode(Hud.Mode.PREPARATION)
	_screen = PrepSquadScreen.new()
	_screen.name = "SquadScreen"
	add_child(_screen)
	_screen.setup(self, _hud.stats)
	_trial.preparation_over.connect(_on_time_up)
	_trial.begin_preparation(match_stats.prep_time)
	_show(Phase.SQUADS)


func time_left() -> float:
	return _trial.preparation_left()


## "04:59".
func time_text() -> String:
	var seconds: int = ceili(time_left())
	return "%02d:%02d" % [seconds / 60, seconds % 60]


func show_squads() -> void:
	_commit_draft()
	_show(Phase.SQUADS)


func show_map() -> void:
	_show(Phase.MAP)


## Plays the plan, if it keeps to the limits.
func confirm() -> void:
	if _done:
		return
	_commit_draft()
	if plan.problem() != "":
		return
	_done = true
	var opening: OpeningPlan = plan.to_opening()
	PrepStore.save_last_plan(_level_key, opening)
	_trial.end_preparation()
	_strategy.operation_map().use(_hud.book, _hud.planner)
	_views.locked = false
	_hud.remove_preparation()
	_hud.visible = true
	_hud.show_mode(Hud.Mode.STRATEGY if _views.view == ViewSwitcher.View.BIRDS_EYE else Hud.Mode.RTS)
	confirmed.emit(opening)
	queue_free()


## The plan is played as it stands; squads past the limits are dropped, last first.
func _on_time_up() -> void:
	_commit_draft()
	plan.trim_to_limits()
	confirm()


## An operation still being edited is kept, if it has a step.
func _commit_draft() -> void:
	if _planner.is_editing():
		if _planner.draft.is_savable():
			book.submit(_planner.draft.to_order())
		_planner.close()
		_planner.say("")


func _show(next: Phase) -> void:
	phase = next
	_screen.visible = phase == Phase.SQUADS
	_frame.visible = phase == Phase.MAP
	phase_changed.emit()


## Hand-written and stored spots sit on this ground, so the map draws them where they are.
static func _ground(opening: OpeningPlan, heights: TerrainHeights) -> void:
	for task: OpeningPlan.Task in opening.tasks:
		for step: OperationStep in task.steps:
			if OperationStep.has_spot(step.kind):
				step.position.y = maxf(heights.height_at(step.position.x, step.position.z), MapGrid.SEA_LEVEL)
