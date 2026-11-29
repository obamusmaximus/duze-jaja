class_name TestUnitSpawner
extends RefCounted
## Debug: puts test units on a battlefield level for feel passes (the pause menu's Test units button): ground units
## spread over each team's island, carryalls full of troopers, a row of fighters and VTOLs, commandos by the airfield
## and Explorers with a demo hold. How many: `TestUnitStats`; where: the level's `BattlefieldStats`, Test unit spots.

const GROUND_TYPES: Array[String] = ["unit_trooper", "unit_rover", "unit_ifv", "unit_tank", "unit_flak",
	"unit_artillery"]
## What each test Explorer carries: 20 troopers, 4 IFVs, a tank and a VTOL (40 of its 40).
const EXPLORER_HOLD: Array[Array] = [["unit_trooper", 20], ["unit_ifv", 4], ["unit_tank", 1], ["unit_vtol", 1]]
## Spacing of further carryalls, Explorers and flyers, metres.
const CARRYALL_SPACING: float = 45.0
const EXPLORER_SPACING: float = 90.0
const FLYER_SPACING: float = 14.0
## The commandos stand this far (metres, along x) inland of their airfield's deck, on the nearest walkable cell within
## this many cells.
const COMMANDO_OFFSET: float = 24.0
const COMMANDO_SEARCH_CELLS: int = 64
## Ground unit spot candidates: a grid this fine (metres), at least this high above the sea, with the ground's slope
## measured over this reach, and this far clear of an airfield's deck.
const SPAWN_STEP: float = 8.0
const SPAWN_MIN_HEIGHT: float = 1.0
const SPAWN_SLOPE_REACH: float = 4.0
const SPAWN_AIRFIELD_CLEARANCE: float = 8.0


static func spawn(level: BattlefieldLevel, counts: TestUnitStats) -> void:
	_spawn_ground(level, counts.unit_count)
	_spawn_carryalls(level, counts.carryalls)
	_spawn_flyers(level, counts.fighters, counts.vtols)
	_spawn_commandos(level, counts.commandos)
	_spawn_explorers(level, counts.explorers)


static func _type(name: String) -> UnitStats:
	return load("res://tuning/%s.tres" % name) as UnitStats


## `unit_count` ground units, half for each team, cycling through the ground types.
static func _spawn_ground(level: BattlefieldLevel, unit_count: int) -> void:
	var per_team: int = unit_count / 2
	if per_team <= 0:
		return
	var spots: Array[Vector2] = level.airfield_spots()
	for team: int in 2:
		var at: PackedVector3Array = _spread_spots(level, spots[team], spots[1 - team], per_team)
		for i: int in at.size():
			level.units.spawn(_type(GROUND_TYPES[i % GROUND_TYPES.size()]), team, at[i] + Vector3.UP * 0.3)


## `count` spots on the land mass of `home` (x, z), nearer it than `enemy_home` and within `spawn_radius` of it, on
## gentle ground and as far apart as they fit: candidates in a fixed shuffled order, each kept if it is clear of those
## kept, with the gap shrunk until enough are.
static func _spread_spots(level: BattlefieldLevel, home: Vector2, enemy_home: Vector2, count: int) -> PackedVector3Array:
	var grid: MapGrid = level.map
	var heights: TerrainHeights = level.heights
	var stats: BattlefieldStats = level.battlefield
	var region: int = grid.region_at_point(Vector3(home.x, 0.0, home.y), 48)
	var deck: Rect2 = Airfield.footprint(level.AIRFIELD_STATS, home).grow(SPAWN_AIRFIELD_CLEARANCE)
	var candidates: Array[Vector3] = []
	var land: Rect2 = grid.bounds
	var max_rise: float = SPAWN_SLOPE_REACH * tan(deg_to_rad(stats.spawn_max_slope_deg))
	var x: float = land.position.x
	while x < land.end.x:
		var z: float = land.position.y
		while z < land.end.y:
			var at := Vector3(x, heights.height_at(x, z), z)
			var spot := Vector2(x, z)
			var own_side: bool = spot.distance_to(home) < spot.distance_to(enemy_home) \
					and (stats.spawn_radius <= 0.0 or spot.distance_to(home) <= stats.spawn_radius)
			if own_side and at.y >= SPAWN_MIN_HEIGHT and not deck.has_point(spot) \
					and _gentle(heights, at, max_rise) and grid.region_at_point(at, 0) == region:
				candidates.append(at)
			z += SPAWN_STEP
		x += SPAWN_STEP
	var random := RandomNumberGenerator.new()
	random.seed = 1
	for i: int in range(candidates.size() - 1, 0, -1):
		var j: int = random.randi_range(0, i)
		var swap: Vector3 = candidates[i]
		candidates[i] = candidates[j]
		candidates[j] = swap
	var out := PackedVector3Array()
	var gap: float = sqrt(float(candidates.size()) * SPAWN_STEP * SPAWN_STEP / float(maxi(count, 1)))
	while out.size() < mini(count, candidates.size()):
		out.clear()
		for at: Vector3 in candidates:
			var clear: bool = true
			for other: Vector3 in out:
				if other.distance_squared_to(at) < gap * gap:
					clear = false
					break
			if clear:
				out.append(at)
				if out.size() == count:
					break
		gap *= 0.85
	return out


static func _gentle(heights: TerrainHeights, at: Vector3, max_rise: float) -> bool:
	for offset: Vector2 in [Vector2.RIGHT, Vector2.LEFT, Vector2.DOWN, Vector2.UP]:
		var near: Vector2 = Vector2(at.x, at.z) + offset * SPAWN_SLOPE_REACH
		if absf(heights.height_at(near.x, near.y) - at.y) > max_rise:
			return false
	return true


## Carryalls hovering over their team's island, their holds full of troopers.
static func _spawn_carryalls(level: BattlefieldLevel, count: int) -> void:
	var spots: Array[Vector2] = [level.battlefield.carryalls_west, level.battlefield.carryalls_east]
	var trooper: UnitStats = _type("unit_trooper")
	for team: int in spots.size():
		for i: int in count:
			var at: Vector3 = level.ground_spot(spots[team] + Vector2(0.0, i * CARRYALL_SPACING))
			var carryall: Carryall = level.fleet.spawn_hovering(team, at)
			while carryall.unit.cargo.load_entry(CargoEntry.new(0, trooper)):
				pass


## A row per team clear of high ground, VTOLs hovering and fighters circling.
static func _spawn_flyers(level: BattlefieldLevel, fighters: int, vtols: int) -> void:
	var spots: Array[Vector2] = [level.battlefield.flyers_west, level.battlefield.flyers_east]
	var types: Array[UnitStats] = []
	for i: int in fighters:
		types.append(_type("unit_fighter"))
	for i: int in vtols:
		types.append(_type("unit_vtol"))
	for team: int in 2:
		for i: int in types.size():
			var at := Vector2(spots[team].x, spots[team].y + (i - (types.size() - 1) * 0.5) * FLYER_SPACING)
			level.units.spawn(types[i], team, level.ground_spot(at))


## A row just inland of each team's airfield, each on the nearest walkable ground.
static func _spawn_commandos(level: BattlefieldLevel, count: int) -> void:
	var grid: MapGrid = level.map
	var commando: UnitStats = _type("unit_commando")
	for team: int in 2:
		var home: Vector2 = level.airfield_spots()[team]
		var deck: Rect2 = Airfield.footprint(level.AIRFIELD_STATS, home)
		var inland: float = deck.end.x + COMMANDO_OFFSET if home.x < 0.0 else deck.position.x - COMMANDO_OFFSET
		for i: int in count:
			var at := Vector2(inland, home.y + (i - (count - 1) * 0.5) * FLYER_SPACING * 0.5)
			var cell: Vector2i = grid.nearest_walkable(grid.cell_of(Vector3(at.x, 0.0, at.y)), COMMANDO_SEARCH_CELLS)
			if cell.x >= 0:
				var centre: Vector3 = grid.cell_center(cell)
				at = Vector2(centre.x, centre.z)
			level.units.spawn(commando, team, level.ground_spot(at))


## Explorers on their team's island, each with the demo hold aboard.
static func _spawn_explorers(level: BattlefieldLevel, count: int) -> void:
	var spots: Array[Vector2] = [level.battlefield.explorer_west, level.battlefield.explorer_east]
	for team: int in 2:
		for i: int in count:
			var at: Vector3 = level.ground_spot(spots[team] + Vector2(0.0, i * EXPLORER_SPACING))
			var explorer: Unit = level.units.spawn(_type("unit_explorer"), team, at)
			explorer.explorer.squads = level.squads
			for row: Array in EXPLORER_HOLD:
				var type: UnitStats = _type(row[0])
				for n: int in row[1]:
					explorer.cargo.load_entry(CargoEntry.new(0, type))
