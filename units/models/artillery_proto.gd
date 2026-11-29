class_name ArtilleryProto
extends Node3D
## Prototype artillery vehicle at true scale (about 7 m long, 3 m wide, 4.6 m to the top of the dish): a six-wheeled
## truck with a low cab at the front and, on its bed, a wide uplink dish turned up to the sky on a short mast, with a
## thin antenna beside it. It calls the orbital strike down, so it carries no gun. Silhouette: the big upturned dish,
## unlike any other ground unit. Attachment point an artist's version must also provide: `Muzzle` (the dish's feed).

## How far the dish leans back from facing straight up, in degrees.
const DISH_TILT: float = 20.0
const DISH_RADIUS: float = 1.7


func _init() -> void:
	for side: float in [-1.0, 1.0]:
		for z: float in [-2.3, 0.6, 2.2]:
			ProtoParts.wheel(self, "Wheel", 0.55, 0.5, Vector3(side * 1.25, 0.55, z), WorldMaterials.Role.HULL_DARK)
	ProtoParts.box(self, "Chassis", Vector3(2.2, 0.5, 6.6), Vector3(0.0, 1.0, 0.0), WorldMaterials.Role.HULL_DARK)
	ProtoParts.box(self, "Cab", Vector3(2.4, 1.2, 1.6), Vector3(0.0, 1.85, -2.5), WorldMaterials.Role.HULL)
	ProtoParts.wedge(self, "Windscreen", Vector3(2.4, 0.6, 0.6), Vector3(0.0, 1.55, -3.6), WorldMaterials.Role.HULL)
	ProtoParts.box(self, "Bed", Vector3(2.6, 0.5, 4.4), Vector3(0.0, 1.5, 0.9), WorldMaterials.Role.HULL_MID)
	ProtoParts.box(self, "Mast", Vector3(0.6, 1.2, 0.6), Vector3(0.0, 2.35, 1.1), WorldMaterials.Role.HULL_DARK)
	var dish: MeshInstance3D = ProtoParts.barrel(self, "Dish", DISH_RADIUS, 0.6, Vector3(0.0, 3.4, 1.2),
		WorldMaterials.Role.HULL)
	var bowl := dish.mesh as CylinderMesh
	bowl.top_radius = DISH_RADIUS
	bowl.bottom_radius = 0.45
	bowl.radial_segments = 12
	dish.rotation_degrees.x = DISH_TILT # Facing up, leaning back.
	ProtoParts.barrel(self, "Feed", 0.08, 1.4, Vector3(0.0, 4.1, 1.45), WorldMaterials.Role.HULL_DARK).rotation_degrees.x = DISH_TILT
	ProtoParts.box(self, "Antenna", Vector3(0.1, 2.4, 0.1), Vector3(-1.05, 2.95, 2.7), WorldMaterials.Role.HULL_DARK)
	ProtoParts.livery_box(self, "Stripe", Vector3(2.42, 0.25, 0.5), Vector3(0.0, 2.1, -2.5))
	ProtoParts.marker(self, "Muzzle", Vector3(0.0, 4.8, 1.65))
