class_name AiPicture
extends RefCounted
## What an AI commander knows of the match at one think, as plain data (`docs/mechanics/ai.md`): its capture points
## as its team knows them, with own strength and the enemy threat near each, and each of its squads with its strength,
## place and role. Built only from the team's own side and its vision (contacts, and last-known records weighted down
## with age), never from the enemy's real units. Simulation.

## What a squad is doing, for the army layer: free to take, running someone else's operation, on one of the AI's
## goals, or guarding one of the team's points.
enum Role { FREE, BUSY, COMMITTED, GARRISON }


class PointInfo extends RefCounted:
	var index: int = 0
	var name: String = ""
	var position := Vector3.ZERO
	## The owner as the team knows it (`CapturePoint.NOBODY` if unknown or nobody's).
	var owner: int = CapturePoint.NOBODY
	var ours: bool = false
	## Linked over the lattice to at least one point.
	var linked: bool = false
	## Ours, and linked to a point that isn't.
	var frontier: bool = false
	## The team's own capture there, 0 to 1 (0 if none).
	var progress: float = 0.0
	var own_strength: float = 0.0
	## Enemy strength the team knows of near it (contacts, and fading last-known records).
	var threat: float = 0.0
	var air_threat: float = 0.0
	## What a push there would meet: the threat plus a prior for an enemy-held or unknown point (`AiStrategy`).
	var defence: float = 0.0
	## Squad ids guarding it.
	var garrison := PackedInt32Array()
	## The name of a running operation of the team with a capture step on it still ahead, else "".
	var claimed_by: String = ""
	## Goal scores and why (`AiStrategy`); 0 means not a candidate.
	var hold_score: float = 0.0
	var hold_reason: String = ""
	var push_score: float = 0.0
	var push_reason: String = ""


class SquadInfo extends RefCounted:
	var id: int = 0
	var name: String = ""
	var squadron: bool = false
	## None of it is on the map: it waits or rides in carryalls.
	var aboard: bool = false
	var strength: float = 0.0
	## The part of `strength` that is ground anti-air (flak), on the map or aboard.
	var anti_air: float = 0.0
	## Its members' middle on the map, else its carryalls', else the mothership.
	var position := Vector3.ZERO
	var operation_id: int = 0
	var role: Role = Role.FREE
	## The point it guards (garrison), else -1.
	var point: int = -1
	## The AI goal it is on (committed), else 0.
	var goal_id: int = 0


var team: int = 0
## Match seconds since the AI began.
var time: float = 0.0
var points: Array[PointInfo] = []
## Squad id to `SquadInfo`.
var squads: Dictionary = {}
var own_strength: float = 0.0
## Strength of the team's ground squads (on the map or aboard), and the part of it that is ground anti-air.
var own_ground: float = 0.0
var own_antiair: float = 0.0
var enemy_strength: float = 0.0
var enemy_air: float = 0.0
var bank: int = 0


## Rebuilds everything from the match. `goal_ops` is operation id to goal id for the AI's active goals.
func rebuild(world: AiWorld, stats: AiStats, now: float, goal_ops: Dictionary) -> void:
	team = world.team
	time = now
	bank = world.economy.bank(team)
	_build_points(world)
	_add_claims(world, goal_ops)
	_add_enemy(world, stats)
	_add_own_units(world, stats)
	_build_squads(world, stats, goal_ops)


func _build_points(world: AiWorld) -> void:
	points.clear()
	var all: Array[CapturePoint] = world.captures.points
	for i: int in all.size():
		var info := PointInfo.new()
		info.index = i
		info.name = all[i].name
		info.position = all[i].position
		info.owner = all[i].owner_known_to(team)
		info.ours = info.owner == team
		if all[i].capturer == team:
			info.progress = all[i].progress
		points.append(info)
	for info: PointInfo in points:
		var near: PackedInt32Array = world.neighbours(info.index)
		info.linked = not near.is_empty()
		if info.ours:
			for other: int in near:
				if not points[other].ours:
					info.frontier = true


## Points that running operations not on an AI goal (the opening's, a player's) are still to capture.
func _add_claims(world: AiWorld, goal_ops: Dictionary) -> void:
	for operation: Operation in world.operations.of_team(team):
		if operation.slots.is_empty() or goal_ops.has(operation.id):
			continue
		for i: int in range(operation.step, operation.steps.size()):
			var step: OperationStep = operation.steps[i]
			if step.kind != OperationStep.Kind.CAPTURE:
				continue
			var index: int = point_near(step.position, world.captures.stats.zone_radius())
			if index >= 0 and points[index].claimed_by == "":
				points[index].claimed_by = operation.name


func _add_enemy(world: AiWorld, stats: AiStats) -> void:
	enemy_strength = 0.0
	enemy_air = 0.0
	var seen: TeamVision = world.vision.of_team(team)
	for id: int in seen.contacts:
		var contact: VisionContact = seen.contacts[id]
		if contact.known:
			_add_threat(contact.position, contact.type, 1.0, stats)
	for id: int in seen.memory:
		if seen.knows(id):
			continue
		var record: LastKnown = seen.memory[id]
		var age: float = world.vision.time - record.time
		var weight: float = stats.memory_weight * maxf(0.0, 1.0 - age / stats.memory_fade)
		if weight > 0.0:
			_add_threat(record.position, record.type, weight, stats)


func _add_threat(at: Vector3, type: UnitStats, weight: float, stats: AiStats) -> void:
	var strength: float = AiWorld.type_strength(type) * weight
	if strength <= 0.0:
		return
	var air: bool = type.flying
	enemy_strength += strength
	if air:
		enemy_air += strength
	for info: PointInfo in points:
		if AiWorld.flat_distance(at, info.position) <= stats.threat_radius:
			info.threat += strength * (stats.air_threat_weight if air else 1.0)
			if air:
				info.air_threat += strength


func _add_own_units(world: AiWorld, stats: AiStats) -> void:
	own_strength = 0.0
	for unit: Unit in world.registry.all_units():
		if not unit.alive or unit.team != team:
			continue
		var strength: float = AiWorld.unit_strength(unit)
		if strength <= 0.0:
			continue
		own_strength += strength
		for info: PointInfo in points:
			if AiWorld.flat_distance(unit.global_position, info.position) <= stats.own_radius:
				info.own_strength += strength


func _build_squads(world: AiWorld, stats: AiStats, goal_ops: Dictionary) -> void:
	squads.clear()
	own_ground = 0.0
	own_antiair = 0.0
	# What each squad has in holds, and where those carryalls are, in one pass over the team's carryalls.
	var held: Dictionary = {} # Squad id to strength.
	var held_air: Dictionary = {} # Squad id to ground anti-air strength.
	var rides: Dictionary = {} # Squad id to a carryall position.
	for unit: Unit in world.registry.all_units():
		if not unit.alive or unit.team != team or unit.carryall == null:
			continue
		for entry: CargoEntry in unit.cargo.entries:
			if entry.squad_id == 0 or entry.supply:
				continue
			held[entry.squad_id] = float(held.get(entry.squad_id, 0.0)) + AiWorld.entry_strength(entry)
			if is_ground_antiair(entry.unit_type):
				held_air[entry.squad_id] = float(held_air.get(entry.squad_id, 0.0)) + AiWorld.entry_strength(entry)
			rides[entry.squad_id] = unit.global_position
	for squad: SquadRecord in world.squads.of_team(team):
		var info := SquadInfo.new()
		info.id = squad.id
		info.name = squad.display_name
		info.squadron = squad.squadron
		var members: Array[Unit] = world.members(squad)
		var middle := Vector3.ZERO
		for unit: Unit in members:
			info.strength += AiWorld.unit_strength(unit)
			if is_ground_antiair(unit.stats):
				info.anti_air += AiWorld.unit_strength(unit)
			middle += unit.global_position
		info.strength += float(held.get(squad.id, 0.0))
		info.anti_air += float(held_air.get(squad.id, 0.0))
		if not info.squadron:
			own_ground += info.strength
			own_antiair += info.anti_air
		info.aboard = members.is_empty()
		if not members.is_empty():
			info.position = middle / float(members.size())
		else:
			info.position = rides.get(squad.id, world.home)
		_assign_role(world, stats, info, goal_ops)
		squads[squad.id] = info
		if info.role == Role.GARRISON:
			points[info.point].garrison.append(info.id)


func _assign_role(world: AiWorld, stats: AiStats, info: SquadInfo, goal_ops: Dictionary) -> void:
	var operation: Operation = world.operations.operation_of(info.id)
	if operation != null:
		info.operation_id = operation.id
	var running: bool = operation != null and not operation.is_done() and not operation.slot(info.id).paused
	if running and goal_ops.has(operation.id):
		info.role = Role.COMMITTED
		info.goal_id = int(goal_ops[operation.id])
		return
	if running and operation.current().kind != OperationStep.Kind.GUARD:
		info.role = Role.BUSY
		return
	# Guarding, done, paused or in no operation: a garrison if it stands on (or guards) an own point.
	var at: Vector3 = operation.current().position if running else info.position
	var index: int = point_near(at, world.captures.stats.zone_radius() if running else stats.own_radius)
	if index >= 0 and points[index].ours and not info.aboard:
		info.role = Role.GARRISON
		info.point = index
	else:
		info.role = Role.FREE


## A ground unit that shoots aircraft (the flak).
static func is_ground_antiair(type: UnitStats) -> bool:
	return type != null and type.anti_air and not type.flying


## The point nearest `at` if within `radius`, else -1.
func point_near(at: Vector3, radius: float) -> int:
	var best: int = -1
	var best_distance: float = INF
	for info: PointInfo in points:
		var distance: float = AiWorld.flat_distance(at, info.position)
		if distance < best_distance:
			best = info.index
			best_distance = distance
	return best if best_distance <= radius else -1

