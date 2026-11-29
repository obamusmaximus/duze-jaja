class_name OperationMap
extends Node
## The operations map's clicks in the strategy view (`docs/mechanics/operations.md`, "The map"). `StrategyControl`
## hands it the mouse first. While a draft is open (`OperationPlanner`): a left press on a step picks it and a drag
## moves it, on a leg's middle handle inserts the armed kind there, on an own squad (or a loaded carryall) assigns or
## drops it, on the ground adds the armed kind after the picked step; a right click on a step deletes it. Capture
## steps sit on capture points, and with the route helper on a capture also takes the points on the way. Otherwise:
## with squads selected, a click on a capture point saves a quick operation (deliver, capture, guard); a click on a
## route picks its operation. Owns the `OperationOverlay`, and the RTS view's `SelectedOperationLines`. A view: it changes operations only through its
## `OperationBook`.

signal playtest_event(event: StringName, data: Dictionary)

var stats: OperationMapStats = preload("res://tuning/operation_map_default.tres")
var planner: OperationPlanner
var book: OperationBook
## The capture point under the cursor (index into `CapturePoints.points`), or -1.
var hover_point: int = -1
## The draft's step under the cursor, or -1.
var hover_step: int = -1
## The draft leg (index into its `RouteLayout.legs`) whose insert handle is under the cursor, or -1.
var hover_leg: int = -1

var _team: int = 0
var _selection: Selection
var _projector: StrategyProjector
var _captures: CapturePoints
var _plan: LevelPlan
var _squads: SquadRegistry
## Own squads at a screen point: `func(point: Vector2) -> PackedInt32Array` (from `StrategyControl`).
var _squads_at: Callable
var _overlay := OperationOverlay.new()
var _lines := SelectedOperationLines.new()
var _layout := RouteLayout.new()
var _drag_step: int = -1
var _drag_start := Vector2.ZERO
var _dragging: bool = false


func setup(team: int, selection: Selection, new_book: OperationBook, new_planner: OperationPlanner,
		projector: StrategyProjector, captures: CapturePoints, plan: LevelPlan, squads: SquadRegistry,
		squads_at: Callable, layer: CanvasLayer) -> void:
	_team = team
	_selection = selection
	book = new_book
	planner = new_planner
	_projector = projector
	_captures = captures
	_plan = plan
	_squads = squads
	_squads_at = squads_at
	_overlay.name = "OperationOverlay"
	layer.add_child(_overlay)
	layer.move_child(_overlay, 0) # Under the markers and outlines.
	_overlay.setup(self, projector, team)
	_overlay.visible = false
	_lines.name = "SelectedOperationLines"
	layer.add_child(_lines)
	layer.move_child(_lines, 0)
	_lines.setup(self, projector, selection)
	_lines.visible = false


func set_shown(on: bool) -> void:
	_overlay.visible = on
	if not on:
		_drag_step = -1
		hover_point = -1
		hover_step = -1
		hover_leg = -1


## The RTS view's lines for the selected units' operations and their squadmates' brackets.
func set_lines_shown(on: bool) -> void:
	_lines.visible = on


func captures() -> CapturePoints:
	return _captures


## Plans with another book and planner (the preparation phase's, then the match's again).
func use(new_book: OperationBook, new_planner: OperationPlanner) -> void:
	book = new_book
	planner = new_planner
	_drag_step = -1


func team() -> int:
	return _team


## Re-reads what the cursor is over (`StrategyControl` calls it at its hover rate).
func hover(point: Vector2, over_hud: bool) -> void:
	hover_point = -1
	hover_step = -1
	hover_leg = -1
	if over_hud:
		return
	hover_point = _point_at(point)
	if planner.is_editing():
		_lay_out_draft()
		hover_step = _layout.step_at(point, stats.node_radius_px * 1.3)
		if hover_step < 0:
			hover_leg = _layout.leg_at(point, stats.insert_radius_px * 1.6, stats.leg_label_min_px)


## Mouse input while editing (presses, drags, releases of the left button). True when used.
func handle(event: InputEvent) -> bool:
	if not planner.is_editing():
		_drag_step = -1
		return false
	if event is InputEventMouseMotion and _drag_step >= 0:
		var point: Vector2 = (event as InputEventMouseMotion).position
		if not _dragging and point.distance_to(_drag_start) > stats.drag_slop_px:
			_dragging = true
		if _dragging:
			_drag_to(point)
		return true
	if not event is InputEventMouseButton:
		return false
	var point: Vector2 = (event as InputEventMouseButton).position
	if event.is_action_released(&"select") and _drag_step >= 0:
		if _dragging:
			playtest_event.emit(&"operation_edit", {"edit": "move", "step": _drag_step})
		_drag_step = -1
		_dragging = false
		return true
	if not event.is_action_pressed(&"select"):
		return false
	_lay_out_draft()
	var step: int = _layout.step_at(point, stats.node_radius_px * 1.3)
	if step >= 0:
		planner.pick_step(step)
		if _layout.spotted[step]:
			_drag_step = step
			_drag_start = point
			_dragging = false
		return true
	var leg: int = _layout.leg_at(point, stats.insert_radius_px * 1.6, stats.leg_label_min_px)
	if leg >= 0:
		planner.pick_step(_layout.legs[leg] - 1)
		_add_at(_layout.leg_middle(leg))
		return true
	var squads: PackedInt32Array = _squads_at.call(point)
	if not squads.is_empty():
		for squad_id: int in squads:
			planner.draft.toggle_squad(squad_id)
		playtest_event.emit(&"operation_edit", {"edit": "squads", "squads": Array(planner.draft.squad_ids)})
		return true
	_add_at(point)
	return true


## A left click that picked no figure, outside editing: a quick operation onto a capture point for the selected
## squads, else picks the operation whose route is there. True when used.
func left_click(point: Vector2) -> bool:
	if planner.is_editing():
		return false
	var index: int = _point_at(point)
	if index >= 0 and _quick(index):
		return true
	for operation: Operation in book.operations_of(_team):
		_layout.build(operation.steps, get_viewport(), _projector, stats.node_radius_px * 2.4)
		if _layout.step_at(point, stats.node_radius_px * 1.3) >= 0:
			planner.pick(operation.id)
			return true
	return false


## A right click without a drag: while editing, deletes the step under it. True when used.
func right_click(point: Vector2) -> bool:
	if not planner.is_editing():
		return false
	_lay_out_draft()
	var step: int = _layout.step_at(point, stats.node_radius_px * 1.3)
	if step < 0:
		return false
	planner.draft.remove_step(step)
	planner.pick_step(step - 1)
	playtest_event.emit(&"operation_edit", {"edit": "delete", "step": step})
	return true


func selected_squads() -> PackedInt32Array:
	return book.selected_squads(_selection, _team)


func squad_spot(squad_id: int) -> Vector3:
	return book.squad_spot(squad_id)


func squad_registry() -> SquadRegistry:
	return _squads


## The capture point nearest `point` on screen, within the snap distance, or -1.
func _point_at(point: Vector2) -> int:
	var best: int = -1
	var best_distance: float = stats.point_snap_px
	for i: int in _captures.points.size():
		var at: Vector2 = _projector.to_screen(get_viewport(), _captures.points[i].position)
		if at.is_finite() and at.distance_to(point) <= best_distance:
			best_distance = at.distance_to(point)
			best = i
	return best


func _lay_out_draft() -> void:
	_layout.build(planner.draft.steps, get_viewport(), _projector, stats.node_radius_px * 2.4)


## Adds the armed kind at a screen point, after the picked step.
func _add_at(point: Vector2) -> void:
	var kind: OperationStep.Kind = planner.armed
	var draft: OperationDraft = planner.draft
	var added: Array[OperationStep] = []
	if not OperationStep.has_spot(kind):
		added.append(OperationStep.make(kind))
	else:
		var index: int = _point_at(point)
		var spot: Vector3 = _captures.points[index].position if index >= 0 else _projector.ground_at(get_viewport(), point)
		if kind == OperationStep.Kind.CAPTURE and index < 0:
			planner.say("CAPTURE GOES ON A CAPTURE POINT")
			return
		if not spot.is_finite():
			return
		if kind == OperationStep.Kind.CAPTURE and planner.route and _plan != null:
			added = _route_to(index)
		if added.is_empty() or not added.back().position.is_equal_approx(spot):
			added.append(OperationStep.make(kind, spot))
	for step: OperationStep in added:
		planner.pick_step(draft.insert_step(step, planner.insert_index()))
	planner.say("")
	playtest_event.emit(&"operation_edit", {"edit": "add", "kind": added[0].kind_name(), "count": added.size()})


## Captures along the lattice to point `index`, from the step before the insert (or the squads), leaving out held
## points and the one the operation is already at.
func _route_to(index: int) -> Array[OperationStep]:
	var draft: OperationDraft = planner.draft
	var from: Vector3 = draft.spot_of(planner.insert_index() - 1)
	if not from.is_finite():
		from = _squads_middle(draft.squad_ids)
	var out: Array[OperationStep] = []
	if not from.is_finite():
		return out
	var held := PackedInt32Array()
	for i: int in _captures.points.size():
		if _captures.points[i].owner == _team:
			held.append(i)
	for step: OperationStep in OperationRoute.captures(_plan, from, index, held):
		var on: CapturePoint = _nearest_point(step.position)
		if on == null:
			continue
		if Vector2(on.position.x - from.x, on.position.z - from.z).length() < 1.0:
			continue # Already there.
		out.append(OperationStep.make(OperationStep.Kind.CAPTURE, on.position))
	return out


func _drag_to(point: Vector2) -> void:
	var draft: OperationDraft = planner.draft
	if _drag_step >= draft.steps.size():
		_drag_step = -1
		return
	var index: int = _point_at(point)
	if index >= 0:
		draft.move_step(_drag_step, _captures.points[index].position)
	elif draft.steps[_drag_step].kind != OperationStep.Kind.CAPTURE:
		var ground: Vector3 = _projector.ground_at(get_viewport(), point)
		if ground.is_finite():
			draft.move_step(_drag_step, ground)


## Saves deliver, capture and guard at point `index` for the selected squads. False without squads.
func _quick(index: int) -> bool:
	var squads: PackedInt32Array = selected_squads()
	if squads.is_empty():
		return false
	var point: CapturePoint = _captures.points[index]
	var steps: Array[OperationStep] = [OperationStep.make(OperationStep.Kind.DELIVER, point.position),
		OperationStep.make(OperationStep.Kind.CAPTURE, point.position),
		OperationStep.make(OperationStep.Kind.GUARD, point.position)]
	var order: Order = Order.save_operation(_team, 0, "TAKE %s" % point.name.to_upper(), steps, squads)
	if book.submit(order):
		planner.pick(order.operation_id)
		playtest_event.emit(&"operation_quick", {"operation": order.operation_id, "point": point.name,
				"squads": Array(squads)})
	return true


func _squads_middle(ids: PackedInt32Array) -> Vector3:
	var sum := Vector3.ZERO
	var count: int = 0
	for squad_id: int in ids:
		var at: Vector3 = squad_spot(squad_id)
		if at.is_finite():
			sum += at
			count += 1
	return sum / float(count) if count > 0 else Vector3.INF


## The capture point at a ground spot (flat distance under a metre), or null.
func _nearest_point(at: Vector3) -> CapturePoint:
	for point: CapturePoint in _captures.points:
		if Vector2(point.position.x - at.x, point.position.z - at.z).length() < 1.0:
			return point
	return null
