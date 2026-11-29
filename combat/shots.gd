class_name Shots
extends Node
## Every shot in the match. Instant shots hit at once; projectiles are plain data (packed arrays, no nodes or physics
## bodies) moved on the fixed tick, homing on their target and hitting on arrival, or vanishing where the target was if
## it died first. A bubble stops any shot at its shell (`capture.md`). Orbital strikes (`WeaponStats.orbital`) are
## called on a spot and land after a delay, hitting the enemy ground units round it. The ShotView draws them.
## Simulation. A playtest probe (event `attack` when a unit opens fire on a new target).

## An instant shot was fired, for tracers and beams (projectiles are drawn from `positions()`).
signal fired(from: Vector3, to: Vector3, source: Unit, weapon: WeaponStats)
## Any shot was fired (instant or projectile), from the muzzle; for sound and flashes.
signal shot_fired(from: Vector3, weapon: WeaponStats, source: Unit)
## A shot landed; for sound and sparks. `target` is the unit it hit (null: ground or a wall), `source` who fired it
## (null once gone).
signal shot_hit(at: Vector3, weapon: WeaponStats, source: Unit, target: Unit)
## An orbital strike was called: it lands at `at` in `delay` seconds (the telegraph). `target` is the unit it was
## called on (null once gone).
signal strike_called(at: Vector3, delay: float, weapon: WeaponStats, source: Unit, target: Unit)
## An orbital strike landed at `at` (the ray).
signal strike_landed(at: Vector3, weapon: WeaponStats, source: Unit)
signal playtest_event(event: StringName, data: Dictionary)

## Projectiles closer than this (metres) to their aim point hit.
const HIT_DISTANCE: float = 0.3
## Orbital strikes come down from this high above where they land, metres (a bubble between stops them).
const STRIKE_HEIGHT: float = 400.0

var _registry: UnitRegistry
var _positions := PackedVector3Array()
var _aims := PackedVector3Array()
var _targets := PackedInt32Array()
var _sources := PackedInt32Array()
var _damages := PackedFloat32Array()
var _speeds := PackedFloat32Array()
## The weapon each shot came from (for its hit effects).
var _weapons: Array[WeaponStats] = []
## Source unit id to the id of the target it last fired at.
var _last_target: Dictionary = {}
## Orbital strikes on their way down: where, seconds left, the caller's team and id, the weapon.
var _strike_points := PackedVector3Array()
var _strike_times := PackedFloat32Array()
var _strike_teams := PackedInt32Array()
var _strike_sources := PackedInt32Array()
var _strike_weapons: Array[WeaponStats] = []
var _found: Array[Unit] = []


func setup(registry: UnitRegistry) -> void:
	_registry = registry
	add_to_group(&"playtest_probe")


func fire(source: Unit, target: Unit, weapon: WeaponStats) -> void:
	_note_target(source, target)
	var muzzle: Vector3 = source.center() - source.global_basis.z * source.stats.radius
	if _registry.is_shielded(source.center(), muzzle):
		muzzle = source.center() # The barrel pokes through a shell the unit is within (or without).
	shot_fired.emit(muzzle, weapon, source)
	if not weapon.projectile:
		var block: float = _registry.shield_crossing(muzzle, target.center())
		if block < INF:
			var stop: Vector3 = muzzle.lerp(target.center(), block)
			fired.emit(muzzle, stop, source, weapon)
			shot_hit.emit(stop, weapon, source, null)
			return
		fired.emit(muzzle, target.center(), source, weapon)
		_hit(target, target.center(), damage_of(weapon, target), source.id, weapon)
		return
	_positions.append(muzzle)
	_aims.append(target.center())
	_targets.append(target.id)
	_sources.append(source.id)
	var damage: float = damage_of(weapon, target)
	_damages.append(damage)
	_speeds.append(weapon.projectile_speed)
	_weapons.append(weapon)
	target.health.incoming += damage


## An instant shot aimed by hand, from `from` to `to`, where it stops. `target` is the unit it hits there, or null
## (ground, a wall, a friend or nothing at all). `struck`: something is there, so it sparks.
func fire_beam(source: Unit, from: Vector3, to: Vector3, target: Unit, struck: bool, weapon: WeaponStats) -> void:
	shot_fired.emit(from, weapon, source)
	fired.emit(from, to, source, weapon)
	if target != null:
		_note_target(source, target)
		_hit(target, to, damage_of(weapon, target), source.id, weapon)
	elif struck:
		shot_hit.emit(to, weapon, source, null)


## A hit delivered by something that flies on its own (a seeker pellet): `target` takes `weapon`'s damage at `at`.
func strike(source: Unit, target: Unit, at: Vector3, weapon: WeaponStats) -> void:
	_note_target(source, target)
	_hit(target, at, damage_of(weapon, target), source.id, weapon)


## An orbital strike called by `source` on `target`: aimed at its ground point, led by `strike_lead` of its motion
## over the delay, it lands after `strike_delay` (`_land_strikes`).
func call_strike(source: Unit, target: Unit, weapon: WeaponStats) -> void:
	_note_target(source, target)
	var at: Vector3 = target.ground_point()
	if target.movement != null:
		at += target.movement.flat_velocity() * weapon.strike_delay * weapon.strike_lead
	if _registry.map != null:
		at.y = _registry.map.surface_height(at)
	shot_fired.emit(source.center() + Vector3.UP * source.stats.height * 0.5, weapon, source)
	strike_called.emit(at, weapon.strike_delay, weapon, source, target)
	_strike_points.append(at)
	_strike_times.append(weapon.strike_delay)
	_strike_teams.append(source.team)
	_strike_sources.append(source.id)
	_strike_weapons.append(weapon)


## Strikes on their way down, for tests and views.
func strike_count() -> int:
	return _strike_points.size()


## Whether a strike coming down from orbit onto `at` crosses a bubble (it stops there).
func strike_shielded(at: Vector3) -> bool:
	return _registry.is_shielded(at + Vector3.UP * STRIKE_HEIGHT, at)


## What one hit of `weapon` does to `target`'s armor.
static func damage_of(weapon: WeaponStats, target: Unit) -> float:
	if weapon.damage_profile == null:
		return DamageProfile.FALLBACK
	return weapon.damage_profile.against(target.stats.armor)


func _note_target(source: Unit, target: Unit) -> void:
	if _last_target.get(source.id, 0) != target.id:
		_last_target[source.id] = target.id
		playtest_event.emit(&"attack", {"unit": source.id, "target": target.id})


func _hit(target: Unit, at: Vector3, damage: float, source_id: int, weapon: WeaponStats) -> void:
	shot_hit.emit(at, weapon, _registry.get_unit(source_id), target)
	target.health.damage(damage, source_id)


## Projectiles in flight, for the view.
func positions() -> PackedVector3Array:
	return _positions


## The id of who fired projectile `i` (an index into `positions()`), and that unit (null once gone).
func source_id_of(i: int) -> int:
	return _sources[i]


func source_of(i: int) -> Unit:
	return _registry.get_unit(_sources[i])


func count() -> int:
	return _positions.size()


func _physics_process(delta: float) -> void:
	_land_strikes(delta)
	var i: int = 0
	while i < _positions.size():
		var target: Unit = _registry.get_unit(_targets[i])
		if target:
			_aims[i] = target.center()
		var to_aim: Vector3 = _aims[i] - _positions[i]
		var step: float = _speeds[i] * delta
		var arrives: bool = to_aim.length() <= step + HIT_DISTANCE
		var next: Vector3 = _aims[i] if arrives else _positions[i] + to_aim.normalized() * step
		var block: float = _registry.shield_crossing(_positions[i], next)
		if block < INF: # It stops on a bubble.
			if target:
				target.health.incoming = maxf(target.health.incoming - _damages[i], 0.0)
			shot_hit.emit(_positions[i].lerp(next, block), _weapons[i], _registry.get_unit(_sources[i]), null)
			_remove(i)
			continue
		if arrives:
			if target:
				target.health.incoming = maxf(target.health.incoming - _damages[i], 0.0)
				shot_hit.emit(target.center(), _weapons[i], _registry.get_unit(_sources[i]), target)
				target.health.damage(_damages[i], _sources[i])
			_remove(i)
			continue
		_positions[i] = next
		i += 1


## Swap-remove: order doesn't matter, and it keeps removal O(1).
func _remove(i: int) -> void:
	var last: int = _positions.size() - 1
	_positions[i] = _positions[last]
	_aims[i] = _aims[last]
	_targets[i] = _targets[last]
	_sources[i] = _sources[last]
	_damages[i] = _damages[last]
	_speeds[i] = _speeds[last]
	_weapons[i] = _weapons[last]
	_positions.resize(last)
	_aims.resize(last)
	_targets.resize(last)
	_sources.resize(last)
	_damages.resize(last)
	_speeds.resize(last)
	_weapons.resize(last)


func _land_strikes(delta: float) -> void:
	var i: int = 0
	while i < _strike_points.size():
		_strike_times[i] -= delta
		if _strike_times[i] > 0.0:
			i += 1
			continue
		_land(_strike_points[i], _strike_teams[i], _strike_sources[i], _strike_weapons[i])
		var last: int = _strike_points.size() - 1
		_strike_points[i] = _strike_points[last]
		_strike_times[i] = _strike_times[last]
		_strike_teams[i] = _strike_teams[last]
		_strike_sources[i] = _strike_sources[last]
		_strike_weapons[i] = _strike_weapons[last]
		_strike_points.resize(last)
		_strike_times.resize(last)
		_strike_teams.resize(last)
		_strike_sources.resize(last)
		_strike_weapons.resize(last)


## The ray lands: every enemy ground unit within `strike_radius` (to its edge) and not under a bubble takes the hit.
func _land(at: Vector3, team: int, source_id: int, weapon: WeaponStats) -> void:
	var source: Unit = _registry.get_unit(source_id)
	strike_landed.emit(at, weapon, source)
	var hit_any: bool = false
	if not strike_shielded(at):
		_registry.units_near(at, weapon.strike_radius + 8.0, _found)
		for other: Unit in _found:
			if not other.alive or not other.is_enemy_of(team) or other.is_flying():
				continue
			var flat := Vector2(other.global_position.x - at.x, other.global_position.z - at.z)
			if flat.length() > weapon.strike_radius + other.stats.radius or strike_shielded(other.ground_point()):
				continue
			hit_any = true
			_hit(other, other.center(), damage_of(weapon, other), source_id, weapon)
	if not hit_any:
		shot_hit.emit(at, weapon, source, null)
