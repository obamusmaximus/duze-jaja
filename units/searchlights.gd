class_name Searchlights
extends RefCounted
## Visual only: searchlights hanging under a hull that sweep the ground below in slow wandering paths, each a
## `SpotLight3D` with no distance fall-off and no shadow plus a faint additive cone of light in the air. Each keeps to
## its own side of the hull. Used by the Explorer's and the carryall's looks (`ExplorerLook`, `CarryallLook`); the
## owner hands it its numbers through `tune` and how lit they are through `aim`.

const CONE_SHADER: Shader = preload("res://units/explorer_beam.gdshader")

var _frame: Node3D
var _lights: Array[Dictionary] = []
var _cone_material := ShaderMaterial.new()
var _rng := RandomNumberGenerator.new()
var _clock: float = 0.0
var _reach: float = 45.0
var _sweep: float = 0.12
var _angle_deg: float = 10.0
var _energy: float = 4.0
var _range: float = 160.0
var _beam_opacity: float = 0.12


## `frame` is the airframe node the lights hang from; `seed` makes each hull sweep its own way (view only).
func _init(frame: Node3D, seed: int) -> void:
	_frame = frame
	_rng.seed = seed
	_clock = _rng.randf() * 100.0
	_cone_material.shader = CONE_SHADER
	_cone_material.set_shader_parameter(&"tint", UiTokens.WORLD_SUN)


## The numbers, read from the owner's stats: how far (metres) a spot wanders, the sweep speed, the cone's half
## angle (degrees), the light's energy and range (metres), and the cone's opacity.
func tune(reach: float, sweep: float, angle_deg: float, energy: float, light_range: float, beam_opacity: float) -> void:
	_reach = reach
	_sweep = sweep
	_angle_deg = angle_deg
	_energy = energy
	_range = light_range
	_beam_opacity = beam_opacity


## Replaces the lights with one at each of `points` (in the frame's space).
func hang(points: Array[Vector3]) -> void:
	clear()
	for at: Vector3 in points:
		_lights.append(_make(at))


func clear() -> void:
	for light: Dictionary in _lights:
		(light.pivot as Node3D).queue_free()
	_lights.clear()


## Points the lights for this frame: `lit` 0 (out) to 1, `view_fade` the unit's view share, `unit` the hull's unit.
func aim(delta: float, lit: float, view_fade: float, unit: Unit) -> void:
	_clock += delta
	var on: bool = lit > 0.001
	var map: MapGrid = unit.registry.map if unit.registry != null else null
	var ground: float = unit.ground_point().y
	var below: Vector3 = unit.global_position
	var sweep: float = _clock * _sweep * TAU * 0.25
	for light: Dictionary in _lights:
		var pivot: Node3D = light.pivot
		pivot.visible = on
		if not on:
			continue
		var spot: SpotLight3D = light.light
		var cone: MeshInstance3D = light.cone
		var speeds: Vector4 = light.speeds
		var phases: Vector4 = light.phases
		# Two slow sweeps and two quicker wobbles per axis: a search pattern that never quite repeats.
		var wander := Vector2(sin(sweep * speeds.x + phases.x) + 0.35 * sin(sweep * speeds.z + phases.z),
			cos(sweep * speeds.y + phases.y) + 0.35 * cos(sweep * speeds.w + phases.w)) / 1.35
		var origin: Vector3 = pivot.global_position
		var side := Vector2(origin.x - below.x, origin.z - below.z) * 0.6 # Each light keeps to its own side.
		var target := Vector3(origin.x + side.x + wander.x * _reach, ground, origin.z + side.y + wander.y * _reach)
		if map != null:
			target.y = maxf(map.ground_height(target), MapGrid.SEA_LEVEL)
		var to: Vector3 = target - origin
		var length: float = maxf(to.length(), 1.0)
		pivot.global_basis = Basis.looking_at(to / length, Vector3.FORWARD)
		spot.spot_angle = _angle_deg
		spot.spot_range = _range
		spot.light_energy = _energy * lit * view_fade
		var spread: float = tan(deg_to_rad(_angle_deg)) * length
		cone.scale = Vector3(spread, length, spread)
		cone.position = Vector3(0.0, 0.0, -length * 0.5)
	_cone_material.set_shader_parameter(&"intensity", _beam_opacity * lit * view_fade)


func _make(at: Vector3) -> Dictionary:
	var pivot := Node3D.new()
	pivot.position = at
	_frame.add_child(pivot)
	var light := SpotLight3D.new()
	light.light_color = UiTokens.WORLD_SUN
	light.shadow_enabled = false
	light.spot_attenuation = 0.0 # No fall-off with distance: a searchlight's pool is as bright at 80 m as at 30 m.
	pivot.add_child(light)
	var cone := MeshInstance3D.new()
	var mesh := CylinderMesh.new()
	mesh.top_radius = 1.0
	mesh.bottom_radius = 0.0
	mesh.height = 1.0
	mesh.radial_segments = 16
	mesh.cap_top = false
	mesh.cap_bottom = false
	cone.mesh = mesh
	cone.material_override = _cone_material
	cone.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	cone.rotation.x = -PI * 0.5 # Its +Y (the wide end) points down the light's -Z.
	pivot.add_child(cone)
	var speeds := Vector4(_rng.randf_range(0.6, 1.4), _rng.randf_range(0.6, 1.4), _rng.randf_range(1.5, 2.6),
		_rng.randf_range(1.5, 2.6))
	var phases := Vector4(_rng.randf() * TAU, _rng.randf() * TAU, _rng.randf() * TAU, _rng.randf() * TAU)
	return {pivot = pivot, light = light, cone = cone, speeds = speeds, phases = phases}
