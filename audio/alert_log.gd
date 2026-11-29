class_name AlertLog
extends RefCounted
## Decides which commander alerts are heard (`docs/mechanics/audio.md`, "Commander alerts"): each kind has a cooldown
## around where it last played (alerts nearby are grouped into it), a gap between two of a kind anywhere, and a gap
## between any two. Remembers the latest alert's place for the jump to it. Pure logic, given the time: no nodes.

enum Kind { CONTACT, UNDER_ATTACK, UNIT_LOST }

## Where the latest heard alert happened; `has_latest` is false until one has.
var latest_point: Vector3 = Vector3.ZERO
var has_latest: bool = false

var _stats: AudioStats
## Kind to Array of [point: Vector3, time: float] of alerts still cooling.
var _recent: Dictionary = {}
## Kind to the time it last played.
var _last_of_kind: Dictionary = {}
var _last_any: float = -INF


func _init(stats: AudioStats) -> void:
	_stats = stats
	for kind: int in Kind.values():
		_recent[kind] = []


## True when an alert of `kind` at `point` at time `now` (seconds) is heard; it then starts its cooldowns. False
## when it is grouped into one already heard.
func try_alert(kind: Kind, point: Vector3, now: float) -> bool:
	var cooldown: float = _cooldown_of(kind)
	var recent: Array = _recent[kind]
	var radius_sq: float = _stats.alert_group_radius * _stats.alert_group_radius
	var grouped: bool = false
	for i: int in range(recent.size() - 1, -1, -1):
		var entry: Array = recent[i]
		if now - (entry[1] as float) >= cooldown:
			recent.remove_at(i)
		elif _flat_distance_sq(entry[0], point) <= radius_sq:
			grouped = true
	if grouped:
		return false
	if now - (_last_of_kind.get(kind, -INF) as float) < _stats.alert_kind_gap:
		return false
	if now - _last_any < _stats.alert_any_gap:
		return false
	recent.append([point, now])
	_last_of_kind[kind] = now
	_last_any = now
	latest_point = point
	has_latest = true
	return true


func _cooldown_of(kind: Kind) -> float:
	match kind:
		Kind.CONTACT:
			return _stats.contact_cooldown
		Kind.UNDER_ATTACK:
			return _stats.attack_cooldown
		_:
			return _stats.lost_cooldown


func _flat_distance_sq(a: Vector3, b: Vector3) -> float:
	return Vector2(a.x - b.x, a.z - b.z).length_squared()
