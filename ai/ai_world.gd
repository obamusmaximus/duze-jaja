class_name AiWorld
extends RefCounted
## What an AI commander may reach (`docs/mechanics/ai.md`): the simulation's services and its team's base, handed
## to every layer. Layers read their own team's side only (squads, units, its team's vision and what it knows of the
## capture points) and change the match only through `issuer`. Simulation.

var team: int = 0
var registry: UnitRegistry
var issuer: CommandIssuer
var squads: SquadRegistry
var operations: Operations
var captures: CapturePoints
var economy: Economy
var production: Production
var vision: Vision
var plan: LevelPlan
## The team's mothership: where new squads wait aboard.
var home := Vector3.ZERO


## How much `type` counts in a fight, whole.
static func type_strength(type: UnitStats) -> float:
	return type.ai_strength if type != null else 0.0


## An own unit on the map: its type's strength scaled by its health.
static func unit_strength(unit: Unit) -> float:
	return type_strength(unit.stats) * unit.health.fraction()


static func entry_strength(entry: CargoEntry) -> float:
	var full: float = maxf(entry.unit_type.max_health, 0.001)
	return type_strength(entry.unit_type) * clampf(entry.health / full, 0.0, 1.0)


## The squad's living members on the map.
func members(squad: SquadRecord) -> Array[Unit]:
	var out: Array[Unit] = []
	for id: int in squad.unit_ids:
		var unit: Unit = registry.get_unit(id)
		if unit != null and unit.alive:
			out.append(unit)
	return out


## Point indices linked to `index` over the lattice.
func neighbours(index: int) -> PackedInt32Array:
	var out := PackedInt32Array()
	for link: Vector2i in plan.links:
		if link.x == index:
			out.append(link.y)
		elif link.y == index:
			out.append(link.x)
	return out


static func flat_distance(a: Vector3, b: Vector3) -> float:
	return Vector2(a.x - b.x, a.z - b.z).length()
