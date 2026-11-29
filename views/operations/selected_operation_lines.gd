class_name SelectedOperationLines
extends Control
## Visual only: in the RTS view, the operation each selected unit's squad is on, drawn faintly on the map
## (`docs/mechanics/operations.md`, "Selected units"): the legs still to go with their step marks, the current step in
## brackets, a dashed tether from the squad to it; and corner brackets round the selected units' squadmates. Which
## operations and squadmates is re-read a few times a second; positions are re-projected every frame.

var _map: OperationMap
var _projector: StrategyProjector
var _selection: Selection
var _layout := RouteLayout.new()
var _since_refresh: float = INF
var _clock: float = 0.0
## The operations to draw, and per operation the selected squads on it (operation id to `PackedInt32Array`).
var _operations: Array[Operation] = []
var _squads_of: Dictionary = {}
## Unit ids of the selected units' squadmates that aren't selected themselves.
var _mates := PackedInt32Array()
var _units: UnitRegistry


func setup(map: OperationMap, projector: StrategyProjector, selection: Selection) -> void:
	_map = map
	_projector = projector
	_selection = selection
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	selection.changed.connect(_mark)


func _mark() -> void:
	_since_refresh = INF


func _process(delta: float) -> void:
	if not visible:
		return
	_clock += delta
	_since_refresh += delta
	if _since_refresh >= 1.0 / _map.stats.selected_refresh_hz:
		_since_refresh = 0.0
		_refresh()
	if not _operations.is_empty() or not _mates.is_empty():
		queue_redraw()


func _refresh() -> void:
	var had: bool = not _operations.is_empty() or not _mates.is_empty()
	_operations.clear()
	_squads_of.clear()
	_mates.clear()
	if _units == null:
		_units = get_tree().get_first_node_in_group(&"unit_registry") as UnitRegistry
	var registry: SquadRegistry = _map.squad_registry()
	if registry == null or not _map.book.runs():
		if had:
			queue_redraw()
		return
	var chosen: PackedInt32Array = _selection.ids()
	for squad_id: int in _map.selected_squads():
		var squad: SquadRecord = registry.get_squad(squad_id)
		if squad == null:
			continue
		for id: int in squad.unit_ids:
			if not chosen.has(id) and not _mates.has(id):
				_mates.append(id)
		var operation: Operation = _operation_of(squad_id)
		if operation == null or operation.is_done():
			continue
		if not _squads_of.has(operation.id):
			_operations.append(operation)
			_squads_of[operation.id] = PackedInt32Array()
		var ids: PackedInt32Array = _squads_of[operation.id]
		ids.append(squad_id)
		_squads_of[operation.id] = ids
	if had:
		queue_redraw()


func _operation_of(squad_id: int) -> Operation:
	for operation: Operation in _map.book.operations_of(_map.team()):
		if operation.slots.has(squad_id):
			return operation
	return null


func _draw() -> void:
	var stats: OperationMapStats = _map.stats
	for operation: Operation in _operations:
		_draw_route(stats, operation, _squads_of.get(operation.id, PackedInt32Array()))
	_draw_mates(stats)


## The legs still to go, dashed in the next step's colour; their step marks; the current step bracketed; tethers.
func _draw_route(stats: OperationMapStats, operation: Operation, squads: PackedInt32Array) -> void:
	var alpha: float = stats.rts_line_alpha
	var r: float = stats.node_radius_px * 0.8
	_layout.build(operation.steps, get_viewport(), _projector, r * OperationOverlay.BADGE_GAP)
	var current: int = clampi(operation.step, 0, operation.steps.size() - 1)
	var target: Vector2 = _layout.points[current]
	for squad_id: int in squads:
		var spot: Vector3 = _map.squad_spot(squad_id)
		var from: Vector2 = _projector.to_screen(get_viewport(), spot) if spot.is_finite() else Vector2.INF
		if from.is_finite() and target.is_finite():
			OperationGlyphs.dashes(self, from, target, Color(UiTokens.BONE, alpha), 4.0, 1.5)
	for leg: int in _layout.legs.size():
		var into: int = _layout.legs[leg]
		var a: Vector2 = _layout.leg_from[leg]
		var b: Vector2 = _layout.leg_to[leg]
		if into <= current or not (a.is_finite() and b.is_finite()):
			continue
		OperationGlyphs.dashes(self, a, b, Color(OperationGlyphs.kind_color(operation.steps[into].kind), alpha), 8.0,
				stats.line_width * 0.7)
	for i: int in range(current, operation.steps.size()):
		var at: Vector2 = _layout.points[i]
		if at.is_finite():
			OperationGlyphs.step_mark(self, at, operation.steps[i].kind, r, stats.line_width * 0.7, alpha)
	if target.is_finite():
		OperationGlyphs.brackets(self, target, r * 1.8, _clock * TAU * stats.current_spin, Color(UiTokens.OFF_WHITE, alpha),
				1.5)


## Corner brackets round each squadmate of a selected unit, in the selection ring's colour.
func _draw_mates(stats: OperationMapStats) -> void:
	if _units == null:
		return
	var area: Rect2 = get_viewport_rect()
	var color := Color(UnitLook.RING_COLOR, 0.85)
	for id: int in _mates:
		var unit: Unit = _units.get_unit(id)
		if unit == null or not unit.alive:
			continue
		var at: Vector2 = _projector.to_screen(get_viewport(), unit.ground_point())
		if at.is_finite() and area.has_point(at):
			OperationGlyphs.brackets(self, at, stats.squadmate_bracket_px, 0.0, color, 1.5)
