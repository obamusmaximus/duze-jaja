class_name CapturePoints
extends Node
## The match's capture points (`docs/mechanics/capture.md`). Ground units standing in a point's zone capture it: one
## at speed 1, each further one of its team adding `extra_unit_speed`. With both teams inside, it stands still; with
## nobody inside, an unfinished capture drains. A captured point raises a bubble, which an enemy team finds as soon as
## any of its units or sensors has line of sight to the bubble's top, at any range, and then keeps knowing about.
## Nothing shoots through a bubble (`shot_crossing`); units and detection pass. Each point has a radar tower
## (`RadarTower`), a sensor for its owner.
## Simulation: add it to the tree, then call `setup`. Group `capture_points`.

## The point changed hands.
signal captured(point: CapturePoint)
## `team` saw the enemy bubble of `point` for the first time.
signal bubble_found(team: int, point: CapturePoint)

var stats: CaptureStats
var points: Array[CapturePoint] = []

var _registry: UnitRegistry
var _vision: Vision
var _heights: TerrainHeights


func setup(registry: UnitRegistry, vision: Vision, heights: TerrainHeights, capture_stats: CaptureStats) -> void:
	_registry = registry
	_vision = vision
	_heights = heights
	stats = capture_stats
	add_to_group(&"capture_points")
	process_physics_priority = -85 # After the units have moved and vision has checked.


func add(point_name: String, at: Vector2) -> CapturePoint:
	var point := CapturePoint.new(point_name, Vector3(at.x, 0.0, at.y))
	_ground(point)
	points.append(point)
	point.tower = RadarTower.new(point, stats)
	if _vision != null:
		_vision.add_sensor(point.tower)
	return point


## The point whose zone holds `at` (the nearest, if zones overlap), or null.
func point_at(at: Vector3) -> CapturePoint:
	var best: CapturePoint = null
	var best_distance: float = INF
	for point: CapturePoint in points:
		var distance: float = Vector2(at.x - point.position.x, at.z - point.position.z).length_squared()
		if distance < best_distance and point.covers(at, stats.zone_radius()):
			best = point
			best_distance = distance
	return best


## How far along the line from `from` to `to` (0 to 1) it first crosses a bubble's shell, or INF if it crosses none.
## A shot is blocked there, both ways and for both teams; a line with both ends inside one bubble crosses nothing.
func shot_crossing(from: Vector3, to: Vector3) -> float:
	var first: float = INF
	if stats == null:
		return first
	var radius: float = stats.bubble_radius()
	var along: Vector3 = to - from
	var a: float = along.length_squared()
	if a < 0.000001:
		return first
	for point: CapturePoint in points:
		if point.owner == CapturePoint.NOBODY:
			continue
		var offset: Vector3 = from - point.position - Vector3.UP * stats.bubble_lift
		# Where |offset + along * t| = radius.
		var b: float = offset.dot(along)
		var under_root: float = b * b - a * (offset.length_squared() - radius * radius)
		if under_root <= 0.0:
			continue
		var root: float = sqrt(under_root)
		for t: float in [(-b - root) / a, (-b + root) / a]:
			if t >= 0.0 and t <= 1.0:
				first = minf(first, t)
				break
	return first


func _physics_process(delta: float) -> void:
	if _registry == null or points.is_empty():
		return
	var units: Array[Unit] = _registry.all_units()
	var radius: float = stats.zone_radius()
	for point: CapturePoint in points:
		_ground(point) # The ground may change during a match.
		## Team to how many of its ground units stand in the zone.
		var standing: Dictionary = {}
		for unit: Unit in units:
			if unit.alive and not unit.is_flying() and point.covers(unit.global_position, radius):
				standing[unit.team] = int(standing.get(unit.team, 0)) + 1
		advance(point, standing, delta)
	if _vision != null:
		_search(units)


## One step of `point` with `standing` (team to units in its zone) there for `delta` seconds.
func advance(point: CapturePoint, standing: Dictionary, delta: float) -> void:
	if standing.size() > 1:
		return # Contested.
	if standing.is_empty():
		_drain(point, stats.decay_speed, delta)
		return
	var team: int = standing.keys()[0]
	var speed: float = 1.0 + stats.extra_unit_speed * float(int(standing[team]) - 1)
	if team == point.owner or (point.capturer != CapturePoint.NOBODY and point.capturer != team):
		_drain(point, speed, delta) # The other team's capture is undone first.
		return
	point.capturer = team
	point.progress = minf(point.progress + speed * delta / stats.capture_time, 1.0)
	if point.progress >= 1.0:
		point.owner = team
		if point.tower != null:
			point.tower.team = team
			if _vision != null:
				_vision.of_team(team)
		point.capturer = CapturePoint.NOBODY
		point.progress = 0.0
		point.found_by = {team: true} # A new bubble: the enemy has to find it.
		point.search_from.clear()
		captured.emit(point)


func _drain(point: CapturePoint, speed: float, delta: float) -> void:
	point.progress = maxf(point.progress - speed * delta / stats.capture_time, 0.0)
	if point.progress <= 0.0:
		point.capturer = CapturePoint.NOBODY


## Lets a few observers of each team that hasn't found an enemy bubble try to see it, taking turns.
func _search(units: Array[Unit]) -> void:
	## Team to its observers: Units and VisionSensors. Made only if a bubble is still to be found.
	var observers: Dictionary = {}
	for point: CapturePoint in points:
		if point.owner == CapturePoint.NOBODY:
			continue
		if observers.is_empty():
			for sensor: VisionSensor in _vision.sensors():
				if sensor.team != CapturePoint.NOBODY:
					(observers.get_or_add(sensor.team, []) as Array).append(sensor)
			for unit: Unit in units:
				if unit.alive:
					(observers.get_or_add(unit.team, []) as Array).append(unit)
		var top: Vector3 = point.position + Vector3.UP * (stats.bubble_lift + stats.bubble_radius())
		for team: int in observers:
			if point.found_by.has(team):
				continue
			var list: Array = observers[team]
			var from: int = point.search_from.get(team, 0)
			for i: int in mini(stats.sight_checks, list.size()):
				if _sees(list[(from + i) % list.size()], top):
					point.found_by[team] = true
					bubble_found.emit(team, point)
					break
			point.search_from[team] = (from + stats.sight_checks) % list.size()


func _sees(observer: Variant, top: Vector3) -> bool:
	if observer is VisionSensor:
		var sensor := observer as VisionSensor
		return _vision.sees_beacon(sensor.reach(), sensor.eye(), top, stats.bubble_signature)
	var unit := observer as Unit
	return _vision.sees_beacon(_vision.reach_of(unit), _vision.eye_of(unit), top, stats.bubble_signature)


func _ground(point: CapturePoint) -> void:
	var height: float = _heights.height_at(point.position.x, point.position.z) if _heights != null else 0.0
	point.position.y = maxf(height, MapGrid.SEA_LEVEL)
