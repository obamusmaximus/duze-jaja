class_name IsthmusOpenings
extends RefCounted
## Hand-written opening plans for the isthmus (`docs/mechanics/match.md`), written for either side: a plan names
## points by their role for the team playing it (its home, its near and far points on each link), and `_side` turns a
## role into the level plan's point for that team. Each plan spends part of the budget, so supply and production have
## money. The preparation screens fill in `plans()` (one per team); the AI commander picks from `catalogue()`.

const TROOPER: StringName = &"trooper"
const ROVER: StringName = &"rover"
const IFV: StringName = &"ifv"
const TANK: StringName = &"tank"
const FLAK: StringName = &"flak"
const FIGHTER: StringName = &"fighter"
const VTOL: StringName = &"vtol"

## Point roles: own home, the north link's own end, middle and far end, the same on the south link, the enemy home and
## the lagoon.
const HOME: String = "HOME"
const NORTH_NEAR: String = "NORTH NEAR"
const NORTH_MID: String = "NORTH MID"
const NORTH_FAR: String = "NORTH FAR"
const SOUTH_NEAR: String = "SOUTH NEAR"
const SOUTH_MID: String = "SOUTH MID"
const SOUTH_FAR: String = "SOUTH FAR"
const ENEMY_HOME: String = "ENEMY HOME"
const LAGOON: String = "LAGOON"


## The default plans in team order: what preparation fills in and a headless trial plays.
static func plans(level: LevelPlan) -> Array[OpeningPlan]:
	return [two_fronts(level, 0), narrows_push(level, 1)]


## Every plan, written for `team`.
static func catalogue(level: LevelPlan, team: int) -> Array[OpeningPlan]:
	return [two_fronts(level, team), narrows_push(level, team), southern_hammer(level, team), fast_spread(level, team)]


## Spread over both links, a two-squad southern push, air cover over the near points.
static func two_fronts(level: LevelPlan, team: int) -> OpeningPlan:
	var plan := OpeningPlan.new()
	plan.name = "TWO FRONTS"
	var home: int = plan.add_group("Home guard", SquadSpec.Job.GUARD, _types({TROOPER: 4, FLAK: 1}))
	var north: int = plan.add_group("North", SquadSpec.Job.ASSAULT, _types({IFV: 1, FLAK: 1, TROOPER: 4, ROVER: 1}))
	var south: int = plan.add_group("South armor", SquadSpec.Job.ASSAULT, _types({TANK: 2, FLAK: 1, TROOPER: 6}))
	var support: int = plan.add_group("South support", SquadSpec.Job.ASSAULT, _types({FLAK: 2, TROOPER: 5}))
	var lagoon: int = plan.add_group("Lagoon", SquadSpec.Job.COVERT, _types({TROOPER: 6}))
	var scouts: int = plan.add_group("Scouts", SquadSpec.Job.SCOUT, _types({FIGHTER: 2}))
	var gunships: int = plan.add_group("Gunships", SquadSpec.Job.PATROL, _types({VTOL: 2}))
	var cover: int = plan.add_group("Air cover", SquadSpec.Job.PATROL, _types({FIGHTER: 4}))
	plan.add_task("HOLD HOME", [home], _hold(level, team, [HOME]))
	plan.add_task("NORTH PUSH", [north], _hold(level, team, [NORTH_NEAR, NORTH_MID]))
	plan.add_task("SOUTH PUSH", [south, support], _hold(level, team, [SOUTH_NEAR, SOUTH_MID]))
	plan.add_task("TAKE LAGOON", [lagoon], _hold(level, team, [LAGOON]))
	plan.add_task("SCOUT RUN", [scouts], _scout(level, team, [NORTH_MID, ENEMY_HOME, SOUTH_FAR, SOUTH_MID, HOME]))
	plan.add_task("AIR COVER", [gunships, cover], _along(level, team, OperationStep.Kind.GUARD, [SOUTH_NEAR, NORTH_NEAR]))
	return plan


## Massed armour through the north link to its far end; a light southern push.
static func narrows_push(level: LevelPlan, team: int) -> OpeningPlan:
	var plan := OpeningPlan.new()
	plan.name = "NARROWS PUSH"
	var home: int = plan.add_group("Home guard", SquadSpec.Job.GUARD, _types({TROOPER: 4, FLAK: 1}))
	var spear: int = plan.add_group("Spearhead", SquadSpec.Job.ASSAULT, _types({TANK: 3, FLAK: 2}))
	var escort: int = plan.add_group("Escort", SquadSpec.Job.ASSAULT, _types({IFV: 2, TROOPER: 5}))
	var south: int = plan.add_group("South", SquadSpec.Job.ASSAULT, _types({IFV: 1, FLAK: 1, TROOPER: 5, ROVER: 1}))
	var lagoon: int = plan.add_group("Lagoon", SquadSpec.Job.COVERT, _types({TROOPER: 4, FLAK: 1}))
	var scouts: int = plan.add_group("Scouts", SquadSpec.Job.SCOUT, _types({FIGHTER: 1}), false)
	var strike: int = plan.add_group("Strike wing", SquadSpec.Job.ASSAULT, _types({FIGHTER: 3, VTOL: 3}))
	plan.add_task("HOLD HOME", [home], _hold(level, team, [HOME]))
	plan.add_task("NARROWS PUSH", [spear, escort], _hold(level, team, [NORTH_NEAR, NORTH_MID, NORTH_FAR]))
	plan.add_task("SOUTH PUSH", [south], _hold(level, team, [SOUTH_NEAR, SOUTH_MID]))
	plan.add_task("TAKE LAGOON", [lagoon], _hold(level, team, [LAGOON]))
	plan.add_task("SCOUT RUN", [scouts], _scout(level, team, [SOUTH_MID, ENEMY_HOME, NORTH_FAR, HOME]))
	plan.add_task("STRIKE", [strike], _along(level, team, OperationStep.Kind.GUARD, [NORTH_NEAR]))
	return plan


## The weight on the south link: two squads hammer through to its far end, a screen holds the north's near point.
static func southern_hammer(level: LevelPlan, team: int) -> OpeningPlan:
	var plan := OpeningPlan.new()
	plan.name = "SOUTHERN HAMMER"
	var home: int = plan.add_group("Home guard", SquadSpec.Job.GUARD, _types({TROOPER: 4, FLAK: 1}))
	var hammer: int = plan.add_group("Hammer", SquadSpec.Job.ASSAULT, _types({TANK: 2, FLAK: 1, TROOPER: 4}))
	var anvil: int = plan.add_group("Anvil", SquadSpec.Job.ASSAULT, _types({IFV: 2, FLAK: 1, TROOPER: 6}))
	var screen: int = plan.add_group("North screen", SquadSpec.Job.GUARD, _types({IFV: 1, FLAK: 1, TROOPER: 4, ROVER: 1}))
	var lagoon: int = plan.add_group("Lagoon", SquadSpec.Job.COVERT, _types({TROOPER: 4, FLAK: 1}))
	var cover: int = plan.add_group("Air cover", SquadSpec.Job.PATROL, _types({FIGHTER: 4}))
	var gunships: int = plan.add_group("Gunships", SquadSpec.Job.ASSAULT, _types({VTOL: 2}))
	plan.add_task("HOLD HOME", [home], _hold(level, team, [HOME]))
	plan.add_task("HAMMER", [hammer, anvil], _hold(level, team, [SOUTH_NEAR, SOUTH_MID, SOUTH_FAR]))
	plan.add_task("NORTH SCREEN", [screen], _hold(level, team, [NORTH_NEAR]))
	plan.add_task("TAKE LAGOON", [lagoon], _hold(level, team, [LAGOON]))
	plan.add_task("HAMMER COVER", [cover, gunships], _along(level, team, OperationStep.Kind.GUARD, [SOUTH_MID]))
	return plan


## Light, fast squads grab every point on its own side and both middles at once; gunships hold the north middle.
static func fast_spread(level: LevelPlan, team: int) -> OpeningPlan:
	var plan := OpeningPlan.new()
	plan.name = "FAST SPREAD"
	var home: int = plan.add_group("Home guard", SquadSpec.Job.GUARD, _types({TROOPER: 4, FLAK: 1}))
	var north: int = plan.add_group("North riders", SquadSpec.Job.ASSAULT, _types({ROVER: 2, TROOPER: 4}))
	var south: int = plan.add_group("South riders", SquadSpec.Job.ASSAULT, _types({ROVER: 2, FLAK: 1, TROOPER: 4}))
	var middle: int = plan.add_group("Saddle team", SquadSpec.Job.ASSAULT, _types({IFV: 2, FLAK: 1, TROOPER: 4}))
	var lagoon: int = plan.add_group("Lagoon", SquadSpec.Job.COVERT, _types({TROOPER: 4, FLAK: 1}))
	var scouts: int = plan.add_group("Scouts", SquadSpec.Job.SCOUT, _types({FIGHTER: 2}), false)
	var gunships: int = plan.add_group("Gunships", SquadSpec.Job.ASSAULT, _types({VTOL: 3}))
	plan.add_task("HOLD HOME", [home], _hold(level, team, [HOME]))
	plan.add_task("NORTH RIDE", [north], _hold(level, team, [NORTH_NEAR, NORTH_MID]))
	plan.add_task("SOUTH RIDE", [south], _hold(level, team, [SOUTH_NEAR]))
	plan.add_task("SADDLE GRAB", [middle], _hold(level, team, [SOUTH_MID]))
	plan.add_task("TAKE LAGOON", [lagoon], _hold(level, team, [LAGOON]))
	plan.add_task("SCOUT RUN", [scouts], _scout(level, team, [NORTH_FAR, ENEMY_HOME, SOUTH_FAR, HOME]))
	plan.add_task("GUNSHIP WATCH", [gunships], _along(level, team, OperationStep.Kind.GUARD, [NORTH_MID]))
	return plan


## The level plan's point name for `role`, seen from `team` (0 plays from the west, 1 from the east).
static func _side(role: String, team: int) -> String:
	var west: Dictionary = {HOME: "W HOME", NORTH_NEAR: "NW", NORTH_MID: "NARROWS", NORTH_FAR: "NE",
			SOUTH_NEAR: "SW", SOUTH_MID: "SADDLE", SOUTH_FAR: "SE", ENEMY_HOME: "E HOME", LAGOON: "LAGOON"}
	var east: Dictionary = {HOME: "E HOME", NORTH_NEAR: "NE", NORTH_MID: "NARROWS", NORTH_FAR: "NW",
			SOUTH_NEAR: "SE", SOUTH_MID: "SADDLE", SOUTH_FAR: "SW", ENEMY_HOME: "W HOME", LAGOON: "LAGOON"}
	return String((west if team == 0 else east)[role])


## `counts` is type id to how many, in order.
static func _types(counts: Dictionary) -> Array[UnitStats]:
	var out: Array[UnitStats] = []
	for id: StringName in counts:
		for i: int in int(counts[id]):
			out.append(UnitCatalog.by_id(id))
	return out


## Captures the points in turn, then guards the last.
static func _hold(level: LevelPlan, team: int, roles: Array[String]) -> Array[OperationStep]:
	var out: Array[OperationStep] = _along(level, team, OperationStep.Kind.CAPTURE, roles)
	out.append(OperationStep.make(OperationStep.Kind.GUARD, out[out.size() - 1].position))
	return out


## Scouts over the points in turn, then lands.
static func _scout(level: LevelPlan, team: int, roles: Array[String]) -> Array[OperationStep]:
	var out: Array[OperationStep] = _along(level, team, OperationStep.Kind.SCOUT, roles)
	out.append(OperationStep.make(OperationStep.Kind.LAND))
	return out


static func _along(level: LevelPlan, team: int, kind: OperationStep.Kind, roles: Array[String]) -> Array[OperationStep]:
	var out: Array[OperationStep] = []
	for role: String in roles:
		var at: Vector2 = level.points[level.point_names.find(_side(role, team))]
		out.append(OperationStep.make(kind, Vector3(at.x, 0.0, at.y)))
	return out
