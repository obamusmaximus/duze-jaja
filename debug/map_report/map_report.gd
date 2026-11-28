extends Node
## Debug: checks a battlefield heightmap against its plan and compares the two sides. Run after repainting:
## `godot --headless --path . res://debug/map_report/map_report.tscn`. Loads the level and prints: load time and grid
## size, the walking route of every link of the plan over the real map grid, the narrowest crossing of each land link
## along the map's middle, and per half of the map the land, level ground, blocked ground and the room round the home
## point. Change `LEVEL` to check another level.

const LEVEL: String = "res://levels/isthmus/isthmus.tscn"
## Ground this flat (degrees) counts as room to build on; how far round a home point it is counted (metres).
const BUILD_SLOPE: float = 8.0
const BUILD_RADIUS: float = 400.0
## How far either side of x = 0 the land links are measured, and the step (metres).
const LINK_REACH: float = 400.0
const LINK_STEP: float = 20.0

var _heights: TerrainHeights
var _grid: MapGrid


func _ready() -> void:
	var started: int = Time.get_ticks_msec()
	var level: BattlefieldLevel = (load(LEVEL) as PackedScene).instantiate()
	add_child(level)
	if not level.is_loaded:
		await level.loaded
	_heights = level.heights
	_grid = level.get_node("MapGrid")
	var land: Vector2 = _grid.size * _grid.cell_size
	print("load %.1f s, grid %d x %d m at %.1f m = %.2f M cells" % [(Time.get_ticks_msec() - started) / 1000.0,
			int(land.x), int(land.y), _grid.cell_size, _grid.size.x * _grid.size.y / 1000000.0])
	var plan: LevelPlan = level.make_plan()
	_report_links(plan)
	_report_crossings()
	_report_sides(plan)
	get_tree().quit()


func _report_links(plan: LevelPlan) -> void:
	var walk: float = (load("res://tuning/unit_trooper.tres") as UnitStats).speed
	for link: Vector2i in plan.links:
		var route: PackedVector2Array = _route(plan.points[link.x], plan.points[link.y])
		var length: float = 0.0
		for i: int in route.size() - 1:
			length += route[i].distance_to(route[i + 1]) * _grid.cell_size / _grid.astar.cell_size.x
		print("%s -> %s: %s" % [plan.point_names[link.x], plan.point_names[link.y], "NO ROUTE" if route.is_empty() \
				else "%d m walked (%d m straight), grunt %d s" % [length,
				plan.points[link.x].distance_to(plan.points[link.y]), length / walk]])


func _route(from: Vector2, to: Vector2) -> PackedVector2Array:
	var a: Vector2i = _grid.nearest_walkable(_grid.cell_of(Vector3(from.x, 0.0, from.y)), 64)
	var b: Vector2i = _grid.nearest_walkable(_grid.cell_of(Vector3(to.x, 0.0, to.y)), 64)
	if a.x < 0 or b.x < 0:
		return PackedVector2Array()
	return _grid.astar.get_point_path(a, b)


## North-south cuts through the middle of the map: each unbroken run of walkable ground is a crossing's width.
func _report_crossings() -> void:
	var narrowest: Array[float] = [INF, INF]
	var x: float = -LINK_REACH
	while x <= LINK_REACH:
		var width: Array[float] = [0.0, 0.0]
		var z: float = _heights.bounds().position.y
		while z < _heights.bounds().end.y:
			var at := Vector3(x, 0.0, z)
			var cell: Vector2i = _grid.cell_of(at)
			# Only the ring's own ground: the islets and the lagoon's sit apart.
			if absf(z) > 250.0 and absf(z) < 1250.0 and _grid.nearest_walkable(cell, 0) == cell:
				width[0 if z < 0.0 else 1] += _grid.cell_size
			z += _grid.cell_size
		for side: int in 2:
			narrowest[side] = minf(narrowest[side], width[side])
		x += LINK_STEP
	print("narrowest walkable width within %d m of the middle: north %d m, south %d m" % [LINK_REACH, narrowest[0],
			narrowest[1]])


func _report_sides(plan: LevelPlan) -> void:
	var totals: Array[Dictionary] = [{}, {}]
	for side: int in 2:
		totals[side] = {"land": 0, "level": 0, "steep": 0, "height": 0.0, "room": 0, "top": 0.0}
	var home: Array[Vector2] = [plan.points[0], plan.points[1]]
	var step: int = 2
	for iz: int in range(1, _heights.samples.y - 1, step):
		for ix: int in range(1, _heights.samples.x - 1, step):
			var h: float = _heights.sample_height(ix, iz)
			var at: Vector2 = _heights.origin + Vector2(ix, iz) * _heights.spacing
			# The ring only: flank islets don't count for a side.
			if h <= 0.0 or absf(at.x) > 1800.0 or absf(at.y) > 1250.0:
				continue
			var slope: float = rad_to_deg(atan(Vector2(
					_heights.sample_height(ix + 1, iz) - _heights.sample_height(ix - 1, iz),
					_heights.sample_height(ix, iz + 1) - _heights.sample_height(ix, iz - 1)).length()
					/ (2.0 * _heights.spacing)))
			var side: int = 0 if at.x < 0.0 else 1
			var sums: Dictionary = totals[side]
			sums["land"] += 1
			sums["height"] += h
			sums["top"] = maxf(sums["top"], h)
			sums["steep"] += int(slope > _grid.stats.max_slope_deg)
			sums["level"] += int(slope <= BUILD_SLOPE)
			sums["room"] += int(slope <= BUILD_SLOPE and at.distance_to(home[side]) <= BUILD_RADIUS)
	var area: float = pow(_heights.spacing * step, 2.0)
	for side: int in 2:
		var sums: Dictionary = totals[side]
		var count: float = maxf(sums["land"], 1.0)
		print("%s: %.2f km2 land, %d%% level (<%d deg), %d%% too steep, mean height %.1f m, top %d m, level ground within %d m of home %d ha" \
				% [["west", "east"][side], count * area / 1000000.0, roundi(sums["level"] * 100.0 / count),
				BUILD_SLOPE, roundi(sums["steep"] * 100.0 / count), sums["height"] / count, sums["top"], BUILD_RADIUS,
				roundi(sums["room"] * area / 10000.0)])
