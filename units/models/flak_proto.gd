class_name FlakProto
extends Node3D
## Prototype anti-air vehicle at true scale (about 5.6 m long, 3 m wide, 4 m to the muzzles): a short hull on two
## tracks, a turret with two long barrels raised to the sky and a radar plate behind them. Silhouette: the high twin
## barrels, unlike any other ground unit. Attachment point an artist's version must also provide: `Muzzle` (between
## the barrel tips).

## How far the barrels are raised from level, in degrees.
const ELEVATION: float = 50.0
const BARREL_LENGTH: float = 3.2


func _init() -> void:
	for side: float in [-1.0, 1.0]:
		ProtoParts.box(self, "Track", Vector3(0.6, 0.8, 5.4), Vector3(side * 1.25, 0.4, 0.0), WorldMaterials.Role.HULL_DARK)
	ProtoParts.box(self, "Hull", Vector3(2.4, 0.9, 5.0), Vector3(0.0, 1.15, 0.0), WorldMaterials.Role.HULL_MID)
	ProtoParts.wedge(self, "Glacis", Vector3(2.4, 0.9, 0.9), Vector3(0.0, 1.15, -2.95), WorldMaterials.Role.HULL_MID)
	ProtoParts.box(self, "Turret", Vector3(2.0, 0.9, 2.0), Vector3(0.0, 2.05, 0.5), WorldMaterials.Role.HULL)
	var angle: float = deg_to_rad(ELEVATION)
	var along := Vector3(0.0, sin(angle), -cos(angle))
	var breech := Vector3(0.0, 2.3, 0.1)
	for side: float in [-1.0, 1.0]:
		var gun: MeshInstance3D = ProtoParts.barrel(self, "Cannon", 0.12, BARREL_LENGTH,
				breech + along * BARREL_LENGTH * 0.5 + Vector3(side * 0.6, 0.0, 0.0), WorldMaterials.Role.HULL_DARK)
		gun.rotation_degrees.x = ELEVATION - 90.0
	ProtoParts.box(self, "Radar", Vector3(1.4, 1.0, 0.12), Vector3(0.0, 3.0, 1.4), WorldMaterials.Role.HULL_DARK)
	ProtoParts.livery_box(self, "Stripe", Vector3(0.5, 0.06, 1.6), Vector3(0.0, 2.53, 0.7))
	ProtoParts.marker(self, "Muzzle", breech + along * BARREL_LENGTH)
