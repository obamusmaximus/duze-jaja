class_name CommanderAlerts
extends Node
## The commander's alert sounds (`docs/mechanics/audio.md`, "Commander alerts"): enemies detected, our units under
## attack, unit lost, for the local team, heard in the RTS and bird's-eye views and silent while the player is in
## first person. Listens to simulation signals (`Vision.contact_gained`, `Health.damaged`, `Unit.died`) and calls
## `Sfx`; `AlertLog` groups them so a big fight doesn't spam. View side: the simulation never knows it exists.

## A heard alert, and where (the jump to the latest alert reads `latest_point`).
signal alerted(kind: AlertLog.Kind, point: Vector3)

const CUES: Dictionary = {
	AlertLog.Kind.CONTACT: &"alert_contact",
	AlertLog.Kind.UNDER_ATTACK: &"alert_under_attack",
	AlertLog.Kind.UNIT_LOST: &"alert_unit_lost",
}

var alert_log: AlertLog

var _team: int = 0
var _registry: UnitRegistry
var _seats: PilotSeats
## Seconds of unpaused play since `setup`: alert cooldowns don't run down in the pause menu.
var _time: float = 0.0
## Enemy unit id to the time it was last gained or lost from contact.
var _contacts: Dictionary = {}


func setup(registry: UnitRegistry, vision: Vision, seats: PilotSeats, local_team: int) -> void:
	_team = local_team
	_registry = registry
	_seats = seats
	alert_log = AlertLog.new(Sfx.stats)
	vision.contact_gained.connect(_on_contact_gained)
	vision.contact_lost.connect(_on_contact_lost)
	registry.unit_added.connect(_watch)
	registry.unit_removed.connect(_on_unit_removed)
	for unit: Unit in registry.all_units():
		_watch(unit)


## Where the latest heard alert happened, and whether there has been one.
func latest_point() -> Vector3:
	return alert_log.latest_point


func has_latest() -> bool:
	return alert_log.has_latest


func _process(delta: float) -> void:
	_time += delta


func _watch(unit: Unit) -> void:
	if unit.team != _team:
		return
	unit.health.damaged.connect(_on_damaged.bind(unit))
	unit.died.connect(_on_died)


func _on_unit_removed(unit: Unit) -> void:
	_contacts.erase(unit.id) # Ids are never reused: a gone enemy's entry would stay for good.


func _on_contact_gained(team: int, unit_id: int) -> void:
	if team != _team:
		return
	var known_before: bool = _contacts.has(unit_id)
	var lost_at: float = _contacts.get(unit_id, 0.0)
	_contacts[unit_id] = _time
	if known_before and _time - lost_at < Sfx.stats.contact_fresh_after:
		return # Found again soon after losing it: not new.
	var unit: Unit = _registry.get_unit(unit_id)
	if unit != null:
		_alert(AlertLog.Kind.CONTACT, unit.global_position)


func _on_contact_lost(team: int, unit_id: int) -> void:
	if team == _team and _contacts.has(unit_id):
		_contacts[unit_id] = _time


func _on_damaged(_amount: float, _source_id: int, unit: Unit) -> void:
	# A killing hit is the "unit lost" alert's, not this one's.
	if is_instance_valid(unit) and unit.alive and unit.health.current > 0.0:
		_alert(AlertLog.Kind.UNDER_ATTACK, unit.global_position)


func _on_died(unit: Unit) -> void:
	_alert(AlertLog.Kind.UNIT_LOST, unit.global_position)


func _alert(kind: AlertLog.Kind, point: Vector3) -> void:
	if _seats.unit_id_of(_team) != 0:
		return # First person: the pilot has the helmet HUD, not the commander's alerts.
	if alert_log.try_alert(kind, point, _time):
		Sfx.play_ui(CUES[kind])
		alerted.emit(kind, point)
