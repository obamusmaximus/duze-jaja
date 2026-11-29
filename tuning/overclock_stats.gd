class_name OverclockStats
extends AbilityStats
## Overclock: for a while the unit's weapon reloads faster (`Unit.reload_boost`). The artillery's ability
## (tuning/ability_overclock_artillery.tres).

## The settings tuned most besides `AbilityStats.KEY`: first in the tuning panel, highlighted.
const KEY_MORE: Array[StringName] = [&"reload_scale"]

@export_group("Overclock")
## How many times faster the weapon's cooldown runs while it lasts.
@export_range(1.0, 6.0, 0.1) var reload_scale: float = 2.5


func start(unit: Unit, _point: Vector3, _target_id: int) -> void:
	unit.reload_boost = reload_scale


func end(unit: Unit) -> void:
	unit.reload_boost = 1.0


func can_use(unit: Unit) -> bool:
	return unit.weapon != null and unit.weapon.has_weapon()
