class_name MatchTrial
extends Node
## A match trial's start (`docs/mechanics/match.md`): builds each team's `OpeningPlan` at once at its mothership,
## carryalls loaded, paid from the opening budget, and saves its operations, which then run. What finds no pad starts
## beside the mothership. Reached through `CommandIssuer` (`Order.opening`), once per team. Simulation. A playtest
## probe (event `opening`).

signal playtest_event(event: StringName, data: Dictionary)
## The preparation timer ran out.
signal preparation_over

## The next level load starts a trial (set by `request`, taken by the level).
static var _requested: bool = false
## Every team, the player's too, is played by an AI commander (headless AI-against-AI runs; `docs/mechanics/ai.md`).
static var ai_everywhere: bool = false

var stats: MatchStats

## Seconds of preparation left; below zero when none is running.
var _prep_left: float = -1.0

var _registry: UnitRegistry
var _economy: Economy
var _squads: SquadRegistry
var _fleet: CarryallFleet
var _operations: Operations
var _heights: TerrainHeights
## Team to its Mothership, and to the Airfield of its helipads.
var _ships: Dictionary = {}
var _helipads: Dictionary = {}
## Teams whose opening is built.
var _opened: Dictionary = {}
## Team to how many carryalls (x) and aircraft (y) have started beside its mothership.
var _beside: Dictionary = {}


## Makes the next level load a trial (call, then reload the level).
static func request() -> void:
	_requested = true


## Whether a trial was asked for; asking again then takes another `request`.
static func take_request() -> bool:
	var asked: bool = _requested
	_requested = false
	return asked


func setup(registry: UnitRegistry, economy: Economy, squads: SquadRegistry, fleet: CarryallFleet,
		operations: Operations, heights: TerrainHeights, match_stats: MatchStats) -> void:
	_registry = registry
	_economy = economy
	_squads = squads
	_fleet = fleet
	_operations = operations
	_heights = heights
	stats = match_stats
	add_to_group(&"match_trial")
	add_to_group(&"playtest_probe")


## `team` starts from `ship`, with `helipads` on its deck.
func add_team(team: int, ship: Mothership, helipads: Airfield) -> void:
	_ships[team] = ship
	_helipads[team] = helipads


## Starts the preparation timer. `preparation_over` says when it runs out.
func begin_preparation(seconds: float) -> void:
	_prep_left = maxf(seconds, 0.0)


func end_preparation() -> void:
	_prep_left = -1.0


func preparing() -> bool:
	return _prep_left >= 0.0


func preparation_left() -> float:
	return maxf(_prep_left, 0.0)


func _physics_process(delta: float) -> void:
	if _prep_left <= 0.0:
		return
	_prep_left = maxf(_prep_left - delta, 0.0)
	if _prep_left == 0.0:
		preparation_over.emit()


## Why `plan` can't be played, or "".
func refusal(plan: OpeningPlan) -> String:
	if plan == null:
		return "no plan"
	return plan.validate(stats, _economy.stats, _hold_volume())


## Builds `team`'s opening. False (and nothing is built) if the plan is refused, the team has no mothership or it has
## opened already.
func open(team: int, plan: OpeningPlan) -> bool:
	if not _ships.has(team) or _opened.has(team):
		return false
	var why: String = refusal(plan)
	if why != "":
		push_warning("Opening refused: %s" % why)
		return false
	_opened[team] = true
	_economy.set_bank(team, stats.opening_budget - plan.cost())
	var ids := PackedInt32Array()
	for group: OpeningPlan.Group in plan.groups:
		var squad: SquadRecord = _build_squadron(team, group) if group.spec.is_squadron() else _build_squad(team, group)
		squad.supplied = group.supplied
		ids.append(squad.id)
	for task: OpeningPlan.Task in plan.tasks:
		var squad_ids := PackedInt32Array()
		for index: int in task.groups:
			squad_ids.append(ids[index])
		var steps: Array[OperationStep] = []
		for step: OperationStep in task.steps:
			var grounded: OperationStep = step.copy()
			if OperationStep.has_spot(step.kind):
				grounded.position.y = maxf(_heights.height_at(step.position.x, step.position.z), MapGrid.SEA_LEVEL)
			steps.append(grounded)
		_operations.save(team, 0, task.name, steps, squad_ids)
	playtest_event.emit(&"opening", {"team": team, "plan": plan.name, "cost": plan.cost(),
			"carryalls": plan.carryalls(_hold_volume()), "bank": _economy.bank(team)})
	return true


func _hold_volume() -> float:
	return CarryallFleet.carryall_type().cargo.volume


## A ground squad, whole, aboard as many carryalls as it takes: on the mothership's free carryall pads, then beside it.
func _build_squad(team: int, group: OpeningPlan.Group) -> SquadRecord:
	var squad: SquadRecord = _squads.create(team, group.spec)
	for id: String in group.spec.type_ids:
		squad.roster.append(id)
	for types: Array in OpeningPlan.loads(group.spec.types(), _hold_volume()):
		var carryall: Carryall = _fleet.claim_on_pad(team)
		if carryall == null:
			carryall = _fleet.spawn_hovering(team, _spot_beside(team, false))
		squad.carrier_ids.append(carryall.unit.id)
		for type: UnitStats in types:
			var entry := CargoEntry.new(0, type)
			entry.squad_id = squad.id
			carryall.unit.cargo.load_entry(entry)
			squad.entries.append(entry)
	return squad


## A squadron: its aircraft parked on free helipads, the rest flying beside the mothership.
func _build_squadron(team: int, group: OpeningPlan.Group) -> SquadRecord:
	var squad: SquadRecord = _squads.create_squadron(team, group.spec)
	var types: Array[UnitStats] = group.spec.types()
	# In the order of command: fixed wings first, as they can't wait for a leader.
	var planes: Array[UnitStats] = types.filter(_is_plane)
	var rest: Array[UnitStats] = types.filter(func(type: UnitStats) -> bool: return not _is_plane(type))
	var field: Airfield = _helipads.get(team)
	for type: UnitStats in planes + rest:
		var parked: bool = field != null and field.free_pads() > 0
		var unit: Unit = _registry.spawn(type, team, field.global_position if parked else _spot_beside(team, true))
		if parked:
			unit.landing.dock(field, field.request_pad(unit.id))
		_squads.attach(squad.id, unit)
		squad.roster.append(String(UnitCatalog.id_of(type)))
	_squads.finish_building(squad)
	return squad


## The next free place beside the team's mothership, on the sea below (a flyer takes its own height): along the ship
## from its middle outward, aircraft in a row further out.
func _spot_beside(team: int, aircraft: bool) -> Vector3:
	var ship: Mothership = _ships[team]
	var counts: Vector2i = _beside.get(team, Vector2i.ZERO)
	var n: int = counts.y if aircraft else counts.x
	_beside[team] = counts + (Vector2i(0, 1) if aircraft else Vector2i(1, 0))
	var along: float = stats.beside_spacing * float((n + 1) / 2) * (1.0 if n % 2 == 1 else -1.0)
	var out: float = stats.beside_gap + (stats.beside_spacing if aircraft else 0.0)
	return ship.side_point(ship.global_position.z + along, out, 0.0)


static func _is_plane(type: UnitStats) -> bool:
	return type.flight_style == UnitStats.FlightStyle.FIXED_WING
