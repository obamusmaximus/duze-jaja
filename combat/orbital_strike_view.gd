class_name OrbitalStrikeView
extends Node3D
## Visual only: orbital strikes (`Shots.strike_called`). While a strike comes due, a glitching ring closes on the
## spot and a thin dashed guide line flickers down from the sky (the telegraph); then the ray lands, a wide glitchy
## column with a burst on the ground, and fades over `WeaponStats.strike_seconds`. Drawn only when its caller or its
## target is drawn (`FogView`), so an unseen battery isn't given away by a strike on nothing the player sees. Made by
## `ShotView`.

const RAY_SHADER: Shader = preload("res://combat/orbital_ray.gdshader")
const MARK_SHADER: Shader = preload("res://combat/orbital_mark.gdshader")
## The ray's drawn height above where it lands, metres.
const RAY_HEIGHT: float = 400.0
## The telegraph's guide line, as a share of the ray's width.
const GUIDE_WIDTH: float = 0.6
## The ground mark reaches this many times the strike's radius, and lies this high above the ground (metres).
const MARK_MARGIN: float = 1.6
const MARK_LIFT: float = 0.4


class Strike:
	extends RefCounted
	var node: Node3D
	var ray: ShaderMaterial
	var mark: ShaderMaterial
	var weapon: WeaponStats
	var delay: float = 0.0
	var age: float = 0.0


var _strikes: Array[Strike] = []


func setup(shots: Shots) -> void:
	shots.strike_called.connect(_on_called)


func _process(delta: float) -> void:
	var i: int = 0
	while i < _strikes.size():
		var strike: Strike = _strikes[i]
		strike.age += delta
		var landed: bool = strike.age >= strike.delay
		var progress: float
		if landed:
			progress = (strike.age - strike.delay) / maxf(strike.weapon.strike_seconds, 0.01)
		else:
			progress = strike.age / maxf(strike.delay, 0.01)
		if landed and progress >= 1.0:
			strike.node.queue_free()
			_strikes.remove_at(i)
			continue
		var fire: float = 1.0 if landed else 0.0
		var width: float = strike.weapon.strike_width * (1.0 if landed else GUIDE_WIDTH)
		for material: ShaderMaterial in [strike.ray, strike.mark]:
			material.set_shader_parameter(&"fire", fire)
			material.set_shader_parameter(&"progress", progress)
		strike.ray.set_shader_parameter(&"width", width)
		i += 1


func _on_called(at: Vector3, delay: float, weapon: WeaponStats, source: Unit, target: Unit) -> void:
	var seen: bool = (source != null and source.is_drawn()) or (target != null and target.is_drawn())
	if not seen:
		return
	var strike := Strike.new()
	strike.weapon = weapon
	strike.delay = delay
	var seed: float = randf()
	strike.node = Node3D.new()
	strike.node.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	add_child(strike.node)
	strike.node.global_position = at
	strike.ray = _material(RAY_SHADER, seed)
	strike.ray.set_shader_parameter(&"height", RAY_HEIGHT)
	var column := QuadMesh.new()
	_add_mesh(strike.node, column, strike.ray, Vector3.ZERO)
	# Big enough that culling never drops the column, which the shader places itself.
	(strike.node.get_child(0) as MeshInstance3D).custom_aabb = AABB(Vector3(-RAY_HEIGHT, -1.0, -RAY_HEIGHT),
		Vector3(RAY_HEIGHT * 2.0, RAY_HEIGHT + 2.0, RAY_HEIGHT * 2.0))
	strike.mark = _material(MARK_SHADER, seed)
	var ground := PlaneMesh.new()
	var size: float = maxf(weapon.strike_radius, 1.0) * MARK_MARGIN * 2.0
	ground.size = Vector2(size, size)
	_add_mesh(strike.node, ground, strike.mark, Vector3.UP * MARK_LIFT)
	_strikes.append(strike)


func _material(shader: Shader, seed: float) -> ShaderMaterial:
	var material := ShaderMaterial.new()
	material.shader = shader
	material.set_shader_parameter(&"core_color", UiTokens.OFF_WHITE)
	material.set_shader_parameter(&"body_color", UiTokens.CYAN)
	material.set_shader_parameter(&"split_color", UiTokens.VIOLET)
	material.set_shader_parameter(&"seed", seed)
	return material


func _add_mesh(parent: Node3D, mesh: Mesh, material: Material, at: Vector3) -> void:
	var instance := MeshInstance3D.new()
	instance.mesh = mesh
	instance.material_override = material
	instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	instance.position = at
	parent.add_child(instance)
