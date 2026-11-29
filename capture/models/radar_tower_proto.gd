class_name RadarTowerProto
extends Node3D
## Visual only: prototype radar tower at true scale (about 26 m tall): a plinth, four legs with bracing round a
## central mast, a cab with a livery band, and a turning radar plate on top. Silhouette: the tall thin tower with a
## wide bar on top, unlike any unit or base. No attachment points.

const HEIGHT: float = 20.0
const LEG_SPREAD: float = 2.2
const BRACE_EVERY: float = 5.0
## Degrees per second the radar plate turns.
const TURN_SPEED: float = 40.0

var _antenna: Node3D


func _init() -> void:
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF # The plate turns in _process.
	ProtoParts.box(self, "Plinth", Vector3(6.5, 1.0, 6.5), Vector3(0.0, 0.5, 0.0), WorldMaterials.Role.STONE_DARK)
	ProtoParts.box(self, "Mast", Vector3(1.4, HEIGHT, 1.4), Vector3(0.0, 1.0 + HEIGHT * 0.5, 0.0),
			WorldMaterials.Role.HULL_MID)
	for x: float in [-1.0, 1.0]:
		for z: float in [-1.0, 1.0]:
			ProtoParts.box(self, "Leg", Vector3(0.4, HEIGHT, 0.4),
					Vector3(x * LEG_SPREAD, 1.0 + HEIGHT * 0.5, z * LEG_SPREAD), WorldMaterials.Role.HULL_DARK)
	var y: float = 1.0 + BRACE_EVERY
	while y < HEIGHT:
		for side: float in [-1.0, 1.0]:
			ProtoParts.box(self, "Brace", Vector3(LEG_SPREAD * 2.0, 0.25, 0.25), Vector3(0.0, y, side * LEG_SPREAD),
					WorldMaterials.Role.TRIM)
			ProtoParts.box(self, "Brace", Vector3(0.25, 0.25, LEG_SPREAD * 2.0), Vector3(side * LEG_SPREAD, y, 0.0),
					WorldMaterials.Role.TRIM)
		y += BRACE_EVERY
	var cab_y: float = 1.0 + HEIGHT + 1.5
	ProtoParts.box(self, "Cab", Vector3(5.6, 3.0, 5.6), Vector3(0.0, cab_y, 0.0), WorldMaterials.Role.HULL)
	ProtoParts.livery_box(self, "Band", Vector3(5.7, 0.6, 5.7), Vector3(0.0, cab_y - 0.9, 0.0))
	_antenna = Node3D.new()
	_antenna.name = "Antenna"
	_antenna.position = Vector3(0.0, cab_y + 1.5, 0.0)
	add_child(_antenna)
	ProtoParts.box(_antenna, "Spindle", Vector3(0.6, 1.2, 0.6), Vector3(0.0, 0.6, 0.0), WorldMaterials.Role.HULL_DARK)
	var plate: MeshInstance3D = ProtoParts.box(_antenna, "Plate", Vector3(8.0, 2.2, 0.35), Vector3(0.0, 2.1, 0.0),
			WorldMaterials.Role.HULL_DARK)
	plate.rotation_degrees.x = -15.0


func _process(delta: float) -> void:
	_antenna.rotate_y(deg_to_rad(TURN_SPEED) * delta)
