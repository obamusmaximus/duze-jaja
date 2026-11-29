class_name ExplorerLook
extends Node3D
## Visual only: the Explorer's searchlights, beacon lights, beam and bubble (`docs/mechanics/explorer.md`). While it
## flies, searchlights under the hull sweep the ground beneath in slow wandering paths (a spot light each, plus a faint
## cone of light in the air); beacon lights on the hull's extremes blink (orange) and strobe (white). Deployed, the
## searchlights go out, a beam shoots up from the top of the hull and the bubble unfurls from its top. Reads the
## `Explorer`'s state; never changes it. Numbers from `ExplorerStats`.

const BUBBLE_SHADER: Shader = preload("res://units/explorer_bubble.gdshader")
const BEAM_SHADER: Shader = preload("res://units/explorer_beam.gdshader")
## Not a `const`: GDScript folds a const resource's properties at compile time, and live edits would not show.
static var lamp_stats: LampStats = preload("res://tuning/lamp_default.tres")
## Where each searchlight hangs, as a direction from the hull's middle (the hull point farthest that way).
const SEARCHLIGHT_DIRS: Array[Vector3] = [Vector3(-0.6, -1.0, -0.7), Vector3(0.6, -1.0, -0.7), Vector3(0.0, -1.0, 0.8),
	Vector3(-0.7, -1.0, 0.3), Vector3(0.7, -1.0, 0.3), Vector3(0.0, -1.0, -0.2)]
## Beacons: a direction from the hull's middle (the hull point farthest that way) and whether it is a white strobe
## (else a team-colour blinker). Tops, bottoms, nose, tail and corners. The wingtips carry the steady red (port) and
## green (starboard) every aircraft has, and the tail a steady white.
const BEACONS: Array[Dictionary] = [
	{dir = Vector3(0.0, 1.0, 0.0), strobe = false}, {dir = Vector3(0.0, -1.0, 0.0), strobe = false},
	{dir = Vector3(0.0, 1.0, 0.9), strobe = false}, {dir = Vector3(0.0, 1.0, -0.9), strobe = false},
	{dir = Vector3(0.0, 0.2, 1.0), strobe = true}, {dir = Vector3(0.0, -0.3, -1.0), strobe = true},
	{dir = Vector3(-1.0, -0.6, -1.0), strobe = false}, {dir = Vector3(1.0, -0.6, -1.0), strobe = false},
	{dir = Vector3(-1.0, -0.6, 1.0), strobe = false}, {dir = Vector3(1.0, -0.6, 1.0), strobe = false}]

var _explorer: Explorer
var _stats: ExplorerStats
var _team: int
## The airframe node (pitches and banks): lights and beacons hang from it.
var _frame: Node3D
## The hull's vertices in the frame's space, to put lights on its surface.
var _hull: HullPoints
var _top := Vector3.ZERO
var _searchlights: Searchlights
## Drawn with every other lamp (`LampField`).
var _lamps := LampSet.new()
var _beam := MeshInstance3D.new()
var _bubble := MeshInstance3D.new()
var _bubble_material := ShaderMaterial.new()
var _beam_material := ShaderMaterial.new()
## How lit the searchlights are, 0 to 1 (out while deployed).
var _lit: float = 1.0
## How much of the unit the local view draws (`UnitLook`).
var _view_fade: float = 1.0
var _rng := RandomNumberGenerator.new()


func setup(explorer: Explorer, team: int, frame: Node3D) -> void:
	_explorer = explorer
	_stats = explorer.stats
	_team = team
	_frame = frame
	_rng.seed = hash(explorer.unit.id) # Each Explorer sweeps its own way; view only, so any seed will do.
	_searchlights = Searchlights.new(frame, _rng.randi())
	_bubble_material.shader = BUBBLE_SHADER
	_bubble_material.set_shader_parameter(&"tint", UiTokens.team_color(team))
	_beam_material.shader = BEAM_SHADER
	_beam_material.set_shader_parameter(&"tint", UiTokens.team_color(team))
	_beam_material.set_shader_parameter(&"falloff", 0.8)
	# Bright all the way up: it ends where the bubble starts, with no gap.
	_beam_material.set_shader_parameter(&"fade_from", 0.97)
	_beam_material.set_shader_parameter(&"floor_light", 0.35)
	_frame.add_child(_lamps)
	var sphere := SphereMesh.new()
	sphere.radius = 1.0
	sphere.height = 2.0
	sphere.radial_segments = 48
	sphere.rings = 24
	_bubble.mesh = sphere
	_bubble.material_override = _bubble_material
	var column := CylinderMesh.new()
	column.top_radius = 0.5
	column.bottom_radius = 0.5
	column.height = 1.0
	column.radial_segments = 12
	column.cap_top = false
	column.cap_bottom = false
	_beam.mesh = column
	_beam.material_override = _beam_material
	for part: MeshInstance3D in [_beam, _bubble]:
		part.top_level = true
		part.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		part.visible = false
		add_child(part)
	_stats.changed.connect(_rebuild)
	lamp_stats.changed.connect(_rebuild)


## Dims the lamps, searchlights, beam and bubble with the unit (hidden altogether with the whole look).
func set_view_fade(share: float) -> void:
	_view_fade = share
	_lamps.set_fade(share)


## Reads the hull's shape from `model` (null: a box from the unit's size) and hangs the lights on it.
func fit_to(model: Node3D) -> void:
	var body: UnitStats = _explorer.unit.stats
	_hull = HullPoints.new(_frame, model, Vector3(body.radius, body.height * 0.5, body.radius))
	_top = _hull.support(Vector3.UP)
	_rebuild()


func _rebuild() -> void:
	_searchlights.clear()
	_lamps.clear()
	if _hull == null:
		return
	var points: Array[Vector3] = []
	for i: int in mini(_stats.searchlight_count, SEARCHLIGHT_DIRS.size()):
		points.append(_hull.support(SEARCHLIGHT_DIRS[i]))
	_searchlights.hang(points)
	_hang_lamps()


func _hang_lamps() -> void:
	var size: float = _stats.beacon_size
	var team: Color = UiTokens.team_color(_team)
	for spec: Dictionary in BEACONS:
		var strobe: bool = spec.strobe
		_lamps.add(_hull.support(spec.dir as Vector3), UiTokens.WORLD_LAMP_WHITE if strobe else team, size,
			lamp_stats.strobe_min_px if strobe else lamp_stats.nav_min_px, 1.0,
			LampSet.Pattern.STROBE if strobe else LampSet.Pattern.BLINK,
			_stats.strobe_period if strobe else _stats.beacon_period, _rng.randf() * (0.25 if strobe else 0.05))
	var slack: float = _explorer.unit.stats.radius * UnitLamps.TIP_SLACK
	_lamps.add(_hull.tip(Vector3.LEFT, slack), UiTokens.WORLD_LAMP_PORT, size, lamp_stats.nav_min_px)
	_lamps.add(_hull.tip(Vector3.RIGHT, slack), UiTokens.WORLD_LAMP_STARBOARD, size, lamp_stats.nav_min_px)
	var tail: Vector3 = _hull.tip(Vector3.BACK, slack)
	_lamps.add(Vector3(0.0, tail.y, tail.z), UiTokens.WORLD_LAMP_WHITE, size, lamp_stats.tail_min_px)


## In step with the physics tick, so the lights move with the interpolated airframe.
func _physics_process(delta: float) -> void:
	var flying: bool = _explorer.state == Explorer.State.FLYING or _explorer.state == Explorer.State.CLIMBING
	var landing: Landing = _explorer.unit.landing
	flying = flying and (landing == null or not landing.is_down()) # Out while it sits on the mothership's pad.
	_lit = move_toward(_lit, 1.0 if flying else 0.0, delta / _stats.searchlight_fade_time)
	_searchlights.tune(_stats.searchlight_reach, _stats.searchlight_sweep, _stats.searchlight_angle_deg,
		_stats.searchlight_energy, _stats.searchlight_range, _stats.searchlight_beam_opacity)
	_searchlights.aim(delta, _lit, _view_fade, _explorer.unit)
	_place_beam_and_bubble()


func _place_beam_and_bubble() -> void:
	var center: Vector3 = _explorer.bubble_center()
	var radius: float = _stats.bubble_radius()
	_bubble.visible = _explorer.bubble > 0.0
	if _bubble.visible:
		_bubble.global_transform = Transform3D(Basis.from_scale(Vector3.ONE * radius), center)
		var unfurl: float = _explorer.bubble
		_bubble_material.set_shader_parameter(&"reveal", 1.0 - pow(1.0 - unfurl, 2.0))
		_bubble_material.set_shader_parameter(&"opacity", _stats.bubble_opacity * _view_fade)
	_beam.visible = _explorer.beam > 0.0
	if _beam.visible:
		var bottom: Vector3 = _frame.global_transform * _top
		var full: float = center.y + radius - bottom.y # Up to the bubble's top, where it starts to unfurl.
		var length: float = maxf(full * (1.0 - pow(1.0 - _explorer.beam, 3.0)), 0.1)
		_beam.global_transform = Transform3D(Basis.from_scale(Vector3(_stats.beam_width, length, _stats.beam_width)),
			bottom + Vector3.UP * length * 0.5)
		_beam_material.set_shader_parameter(&"intensity", 1.2 * _explorer.beam * _view_fade)
