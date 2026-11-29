class_name Order
extends RefCounted
## A command from a player or an AI, as plain data: unit ids and a target point or unit id, never node references,
## so it can go over the network and into saves later. Sent through `CommandIssuer.issue()`, the only way in.

enum Kind { MOVE, ATTACK, ATTACK_MOVE, STOP, PRODUCE, CANCEL, DELIVER, MARKER, CLEAR_MARKER, INHABIT, LEAVE, ABILITY, LAND, BUILD_EXPLORER, CANCEL_EXPLORER, LOAD_EXPLORER, PICKUP, BOARD, FORM_SQUAD,
		SAVE_OPERATION, END_OPERATION, PAUSE_OPERATION, RESUME_OPERATION, GO_OPERATION, OPENING, ESCORT }

## How a carryall puts its cargo down. Only landing exists so far; para-drop falls back to it.
enum DeliveryMode { LAND, PARADROP }

var kind: Kind = Kind.STOP
## The issuing team; the issuer refuses units that aren't its own.
var team: int = 0
var unit_ids: PackedInt32Array = PackedInt32Array()
## Ground point for move and attack-move.
var target_position: Vector3 = Vector3.ZERO
## Unit id for attack and escort (the ward); 0 for none.
var target_unit_id: int = 0
## Add after the orders already queued (a waypoint) instead of replacing them.
var queued: bool = false
## Produce: the squad to build.
var squad_spec: SquadSpec
## Produce: the production line (0 up) to queue it on; -1 picks the least busy one.
var line: int = -1
## Cancel: the ticket `produce` was given (`Production.queue`).
var ticket: int = 0
## Deliver: how the cargo is put down.
var mode: DeliveryMode = DeliveryMode.LAND
## A carryall's own land order back to a mothership pad after a delivery (not given by players).
var returning: bool = false
## Deliver: a carryall's deploy (F). After unloading it stays set down until F again, instead of flying home.
var stay: bool = false
## Move and deliver: a carryall ordered onto a capture point, which flies there faster (set by the `CommandIssuer`).
var rush: bool = false
## Squadron members given one move or attack together share this (from 1; set by the `CommandIssuer`): they fly there
## in a V (`SquadronWing`). 0: on its own.
var formation_id: int = 0
## Inhabit: the rest of the unit's squadron leaves its orders and follows in a V.
var lead_wing: bool = false
## Marker: what kind to put at `target_position`. Clear marker: `marker_id` names the marker to take away.
var marker_kind: MapMarker.Kind = MapMarker.Kind.ATTACK
var marker_id: int = 0
## Land: the airfield to land at (`Airfield.airfield_id`); 0 for the nearest own one with room.
var airfield_id: int = 0
## Load Explorer: the unit type (`UnitCatalog.id_of`) and how many to put aboard (negative: take off again).
var type_id: StringName = &""
var count: int = 0
## Operation orders: which one (0 on a save: a new one, whose id the issuer writes here), and on a save its name,
## steps and squads. Pause and resume: the squads (none: all of them).
var operation_id: int = 0
var operation_name: String = ""
var operation_steps: Array[OperationStep] = []
var squad_ids: PackedInt32Array = PackedInt32Array()
## Opening: the plan the team's match starts with (`MatchTrial`).
var opening_plan: OpeningPlan
## The operation whose runner (or guard supply) gave this order (0: a player or AI directly, which pauses a squad's operation).
var from_operation: int = 0
## Move and attack-move: each ground unit in a squad goes no faster than its squad's slowest (the operation runner).
var keep_pace: bool = false
## That speed for this unit's own order, metres per second (set by the `CommandIssuer`); 0 for no limit.
var pace: float = 0.0


static func move(by_team: int, ids: PackedInt32Array, point: Vector3, add_to_queue: bool = false) -> Order:
	return _make(Kind.MOVE, by_team, ids, point, 0, add_to_queue)


static func attack_move(by_team: int, ids: PackedInt32Array, point: Vector3, add_to_queue: bool = false) -> Order:
	return _make(Kind.ATTACK_MOVE, by_team, ids, point, 0, add_to_queue)


static func attack(by_team: int, ids: PackedInt32Array, target_id: int, add_to_queue: bool = false) -> Order:
	return _make(Kind.ATTACK, by_team, ids, Vector3.ZERO, target_id, add_to_queue)


## Units `ids` escort the own unit `ward_id`: they follow it (a squadron in its V round it), fight known enemies that
## come within their `escort_leash` of it and come back to it. Done when it dies or lands on a mothership pad.
static func escort(by_team: int, ids: PackedInt32Array, ward_id: int, add_to_queue: bool = false) -> Order:
	return _make(Kind.ESCORT, by_team, ids, Vector3.ZERO, ward_id, add_to_queue)


static func stop(by_team: int, ids: PackedInt32Array) -> Order:
	return _make(Kind.STOP, by_team, ids, Vector3.ZERO, 0, false)


## Queue `spec` on a line of the team's mothership (`line` -1: the least busy).
static func produce(by_team: int, spec: SquadSpec, on_line: int = -1) -> Order:
	var order := _make(Kind.PRODUCE, by_team, PackedInt32Array(), Vector3.ZERO, 0, false)
	order.squad_spec = spec
	order.line = on_line
	return order


## Carryalls `ids` fly what they hold to `point`, land, put it down there and return to a mothership pad. A
## carryall's deploy ability is this at the spot it is over, flagged `stay`.
static func deliver(by_team: int, ids: PackedInt32Array, point: Vector3, delivery_mode: DeliveryMode = DeliveryMode.LAND) -> Order:
	var order := _make(Kind.DELIVER, by_team, ids, point, 0, false)
	order.mode = delivery_mode
	return order


## Carryalls `ids` land at `point` and wait there to take units aboard (what an empty carryall's ability gives).
static func pickup(by_team: int, ids: PackedInt32Array, point: Vector3) -> Order:
	return _make(Kind.PICKUP, by_team, ids, point, 0, false)


## Units `ids` walk to the carryall `carryall_id`, waiting on a pick-up, and board it.
static func board(by_team: int, ids: PackedInt32Array, carryall_id: int, add_to_queue: bool = false) -> Order:
	return _make(Kind.BOARD, by_team, ids, Vector3.ZERO, carryall_id, add_to_queue)


## Units `ids` become a squad (the ground units) and a squadron (the aircraft); carryalls and Explorers are left out.
## Their orders stand.
static func form_squad(by_team: int, ids: PackedInt32Array) -> Order:
	return _make(Kind.FORM_SQUAD, by_team, ids, Vector3.ZERO, 0, false)


## Units `ids` use their abilities now (never queued; their other orders stand). A targeted ability is aimed at
## `point` or the unit `target_id`.
static func ability(by_team: int, ids: PackedInt32Array, point: Vector3 = Vector3.ZERO, target_id: int = 0) -> Order:
	return _make(Kind.ABILITY, by_team, ids, point, target_id, false)


## Flyers `ids` land on a pad of the airfield `at_airfield` to repair, or with 0 of the nearest own airfield with
## room. For the unit its team's player is flying this switches the autopilot instead: on, to fly there and land, or
## off, to hand the controls back (after taking off, if it is on a pad).
static func land(by_team: int, ids: PackedInt32Array, at_airfield: int = 0, add_to_queue: bool = false) -> Order:
	var order := _make(Kind.LAND, by_team, ids, Vector3.ZERO, 0, add_to_queue)
	order.airfield_id = at_airfield
	return order


## The team's player takes over its unit `unit_id` (`PilotSeats`).
static func inhabit(by_team: int, unit_id: int, with_wing: bool = false) -> Order:
	var order := _make(Kind.INHABIT, by_team, PackedInt32Array([unit_id]), Vector3.ZERO, 0, false)
	order.lead_wing = with_wing
	return order


## The team's player leaves the unit they inhabit.
static func leave(by_team: int) -> Order:
	return _make(Kind.LEAVE, by_team, PackedInt32Array(), Vector3.ZERO, 0, false)


## Put a map marker of `kind` on the ground at `point` (no units involved).
static func place_marker(by_team: int, kind: MapMarker.Kind, point: Vector3) -> Order:
	var order := _make(Kind.MARKER, by_team, PackedInt32Array(), point, 0, false)
	order.marker_kind = kind
	return order


## Take the team's marker `id` off the map.
static func clear_marker(by_team: int, id: int) -> Order:
	var order := _make(Kind.CLEAR_MARKER, by_team, PackedInt32Array(), Vector3.ZERO, 0, false)
	order.marker_id = id
	return order


## Start an Explorer on the team's mothership pad.
static func build_explorer(by_team: int) -> Order:
	return _make(Kind.BUILD_EXPLORER, by_team, PackedInt32Array(), Vector3.ZERO, 0, false)


## Stop the Explorer being built and get the credits back.
static func cancel_explorer(by_team: int) -> Order:
	return _make(Kind.CANCEL_EXPLORER, by_team, PackedInt32Array(), Vector3.ZERO, 0, false)


## Put `how_many` units of a type into the Explorer on the team's pad, built or building (negative: take them off).
static func load_explorer(by_team: int, unit_type_id: StringName, how_many: int = 1) -> Order:
	var order := _make(Kind.LOAD_EXPLORER, by_team, PackedInt32Array(), Vector3.ZERO, 0, false)
	order.type_id = unit_type_id
	order.count = how_many
	return order


## Make an operation (`id` 0) or replace one's name, steps and squads (`Operations.save`).
static func save_operation(by_team: int, id: int, name_of: String, steps: Array[OperationStep],
		squads: PackedInt32Array) -> Order:
	var order := _make_operation(Kind.SAVE_OPERATION, by_team, id, squads)
	order.operation_name = name_of
	order.operation_steps.assign(steps)
	return order


static func end_operation(by_team: int, id: int) -> Order:
	return _make_operation(Kind.END_OPERATION, by_team, id)


## Pause the operation for `squads` (none: all of them).
static func pause_operation(by_team: int, id: int, squads: PackedInt32Array = PackedInt32Array()) -> Order:
	return _make_operation(Kind.PAUSE_OPERATION, by_team, id, squads)


static func resume_operation(by_team: int, id: int, squads: PackedInt32Array = PackedInt32Array()) -> Order:
	return _make_operation(Kind.RESUME_OPERATION, by_team, id, squads)


## The commander's go, for an operation waiting at a wait or guard step.
static func go_operation(by_team: int, id: int) -> Order:
	return _make_operation(Kind.GO_OPERATION, by_team, id)


## The team's opening, once per match (`MatchTrial`): everything in `plan` is bought and built at its mothership.
static func opening(by_team: int, plan: OpeningPlan) -> Order:
	var order := _make(Kind.OPENING, by_team, PackedInt32Array(), Vector3.ZERO, 0, false)
	order.opening_plan = plan
	return order


static func _make_operation(new_kind: Kind, by_team: int, id: int, squads: PackedInt32Array = PackedInt32Array()) -> Order:
	var order := _make(new_kind, by_team, PackedInt32Array(), Vector3.ZERO, 0, false)
	order.operation_id = id
	order.squad_ids = squads
	return order


## Take the queued or building squad with `ticket` off its line and get the credits back.
static func cancel(by_team: int, production_ticket: int) -> Order:
	var order := _make(Kind.CANCEL, by_team, PackedInt32Array(), Vector3.ZERO, 0, false)
	order.ticket = production_ticket
	return order


## This order for one unit of the group, with its own target point (its place in a group move).
func for_unit(unit_id: int, point: Vector3) -> Order:
	var order := _make(kind, team, PackedInt32Array([unit_id]), point, target_unit_id, queued)
	order.mode = mode
	order.returning = returning
	order.stay = stay
	order.rush = rush
	order.airfield_id = airfield_id
	order.formation_id = formation_id
	order.from_operation = from_operation
	order.keep_pace = keep_pace
	return order


func kind_name() -> String:
	return String(Kind.keys()[kind]).to_lower()


func to_dict() -> Dictionary:
	return {
		"kind": kind_name(), "team": team, "unit_ids": Array(unit_ids), "target_position": target_position,
		"target_unit_id": target_unit_id, "queued": queued,
		"squad": squad_spec.to_dict() if squad_spec else {}, "line": line, "ticket": ticket, "mode": DeliveryMode.keys()[mode],
		"marker": MapMarker.Kind.keys()[marker_kind], "marker_id": marker_id, "airfield": airfield_id, "rush": rush,
		"type": String(type_id), "count": count, "formation": formation_id, "lead_wing": lead_wing,
		"operation": operation_id, "operation_name": operation_name, "squads": Array(squad_ids),
		"steps": operation_steps.map(func(step: OperationStep) -> Dictionary: return step.to_dict()),
		"from_operation": from_operation, "keep_pace": keep_pace, "pace": pace,
		"opening": opening_plan.to_dict() if opening_plan != null else {},
	}


static func _make(new_kind: Kind, by_team: int, ids: PackedInt32Array, point: Vector3, target_id: int, add_to_queue: bool) -> Order:
	var order := Order.new()
	order.kind = new_kind
	order.team = by_team
	order.unit_ids = ids
	order.target_position = point
	order.target_unit_id = target_id
	order.queued = add_to_queue
	return order
