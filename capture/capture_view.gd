class_name CaptureView
extends Node3D
## Visual only: the capture points as the local player knows them (`docs/mechanics/capture.md`). Each has a ring on the
## ground round its zone, its radar tower (`CaptureStats.tower_model`, livery in the known owner's colour), a name with the progress of a capture the player's team knows of (its own, or one
## against its point), and once the team knows who owns it, a bubble in their colour. An enemy bubble found once stays
## drawn. Reads `CapturePoints`; never changes it.

const BUBBLE_SHADER: Shader = preload("res://units/explorer_bubble.gdshader")
const RING_SEGMENTS: int = 128
## Metres: the ring's width, how far it floats over the ground, and the name's height above the ground.
const RING_WIDTH: float = 1.2
const RING_LIFT: float = 0.4
const LABEL_HEIGHT: float = 32.0
const NEUTRAL: Color = UiTokens.OFF_WHITE

var _captures: CapturePoints
var _heights: TerrainHeights
var _team: int = 0
## One per point, in step with `CapturePoints.points`.
var _marks: Array[Dictionary] = []
var _font: Font
var _dirty: bool = true


func setup(captures: CapturePoints, heights: TerrainHeights, team: int) -> void:
	_captures = captures
	_heights = heights
	_team = team
	_font = UiThemeBuilder.face(UiTokens.FACE_CONDENSED)
	captures.stats.changed.connect(_on_stats_changed)
	for point: CapturePoint in captures.points:
		_marks.append(_make(point))


func _on_stats_changed() -> void:
	_dirty = true
	for mark: Dictionary in _marks:
		mark.tower_team = -2 # Rebuilt, in case the model changed.


## The ground changed: the rings are laid on it again.
func mark_changed(_area: Variant = null) -> void:
	_dirty = true


func _process(delta: float) -> void:
	if _captures == null:
		return
	var stats: CaptureStats = _captures.stats
	for i: int in _marks.size():
		var point: CapturePoint = _captures.points[i]
		var mark: Dictionary = _marks[i]
		var shown: int = point.owner_known_to(_team)
		if shown != mark.tower_team:
			_build_tower(mark, shown)
			_dirty = true
		if _dirty:
			_lay(point, mark)
		var color: Color = NEUTRAL if shown == CapturePoint.NOBODY else UiTokens.team_color(shown)
		(mark.material as StandardMaterial3D).albedo_color = color
		var label: Label3D = mark.label
		label.modulate = color
		label.text = point.name
		if point.progress > 0.0 and (point.capturer == _team or point.owner == _team):
			label.text = "%s\n%d%%" % [point.name, floori(point.progress * 100.0)]
			label.modulate = UiTokens.team_color(point.capturer)
		var bubble: MeshInstance3D = mark.bubble
		if shown != mark.shown:
			mark.shown = shown
			mark.reveal = 0.0
		bubble.visible = shown != CapturePoint.NOBODY
		if not bubble.visible:
			continue
		mark.reveal = minf(float(mark.reveal) + delta / stats.unfurl_time, 1.0)
		var material: ShaderMaterial = mark.skin
		material.set_shader_parameter(&"tint", color)
		material.set_shader_parameter(&"reveal", 1.0 - pow(1.0 - float(mark.reveal), 2.0))
		material.set_shader_parameter(&"opacity", stats.bubble_opacity)
	_dirty = false


func _make(point: CapturePoint) -> Dictionary:
	var material := StandardMaterial3D.new()
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.cull_mode = BaseMaterial3D.CULL_DISABLED
	var ring := MeshInstance3D.new()
	ring.mesh = ArrayMesh.new()
	ring.material_override = material
	var label := Label3D.new()
	label.font = _font
	label.font_size = UiTokens.TEXT_SMALL
	label.pixel_size = 0.0011
	label.fixed_size = true
	label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	label.no_depth_test = true
	label.shaded = false
	label.outline_modulate = UiTokens.HUD_EDGE
	label.outline_size = UiTokens.BORDER * 2
	var skin := ShaderMaterial.new()
	skin.shader = BUBBLE_SHADER
	var bubble := MeshInstance3D.new()
	var sphere := SphereMesh.new()
	sphere.radius = 1.0
	sphere.height = 2.0
	sphere.radial_segments = 64
	sphere.rings = 32
	bubble.mesh = sphere
	bubble.material_override = skin
	bubble.visible = false
	for part: GeometryInstance3D in [ring, bubble]:
		part.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	for part: Node3D in [ring, label, bubble]:
		add_child(part)
	return {ring = ring, tower = null, tower_team = -2, label = label, bubble = bubble, skin = skin,
		material = material, shown = CapturePoint.NOBODY, reveal = 0.0}


## A new tower model with `team`'s livery (-1: none), in place of the old one.
func _build_tower(mark: Dictionary, team: int) -> void:
	var old: Node3D = mark.tower
	if old != null:
		old.queue_free()
	mark.tower = null
	mark.tower_team = team
	var scene: PackedScene = _captures.stats.tower_model
	if scene == null:
		return
	var tower: Node3D = ModelFit.instance(scene, 1.0, 0.0, team)
	add_child(tower)
	mark.tower = tower


## Places the point's parts, with the ring laid along the ground (or the sea) round the zone.
func _lay(point: CapturePoint, mark: Dictionary) -> void:
	var stats: CaptureStats = _captures.stats
	var tower: Node3D = mark.tower
	if tower != null:
		tower.position = point.position
	(mark.label as Node3D).position = point.position + Vector3.UP * LABEL_HEIGHT
	var bubble: Node3D = mark.bubble
	bubble.transform = Transform3D(Basis.from_scale(Vector3.ONE * stats.bubble_radius()),
		point.position + Vector3.UP * stats.bubble_lift)
	var points := PackedVector3Array()
	for i: int in RING_SEGMENTS + 1:
		var angle: float = TAU * float(i) / RING_SEGMENTS
		var out := Vector3(cos(angle), 0.0, sin(angle))
		for radius: float in [stats.zone_radius() - RING_WIDTH, stats.zone_radius()]:
			var at: Vector3 = point.position + out * radius
			var height: float = _heights.height_at(at.x, at.z) if _heights != null else 0.0
			at.y = maxf(height, MapGrid.SEA_LEVEL) + RING_LIFT
			points.append(at)
	var arrays: Array = []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = points
	var mesh: ArrayMesh = (mark.ring as MeshInstance3D).mesh
	mesh.clear_surfaces()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLE_STRIP, arrays)
