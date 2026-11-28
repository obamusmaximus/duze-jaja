class_name IsthmusBlockout
extends RefCounted
## Makes the isthmus level's sample heightmap: two team islands joined into a ring round a lagoon by two land links
## (a narrow northern choke and a wide southern saddle), a home plateau on each side at the same height, massifs and
## hills for cover and sight lines, level ground under every capture point of `IsthmusPlan`, and islets and sea stacks
## on the flanks. A starting point to paint over (`docs/terrain_painting.md`); the PNG is the source of truth once it
## exists. All sizes are metres (x east, z south).

## The outer coast and the lagoon's shore, before the coastline noise.
const OUTER: Array[Vector2] = [Vector2(-1670, -90), Vector2(-1590, -470), Vector2(-1330, -770), Vector2(-960, -950),
	Vector2(-560, -975), Vector2(-390, -905), Vector2(-290, -835), Vector2(-165, -815), Vector2(0, -878),
	Vector2(165, -815), Vector2(290, -845), Vector2(430, -935), Vector2(880, -985), Vector2(1250, -830),
	Vector2(1570, -480), Vector2(1650, -60), Vector2(1560, 300), Vector2(1680, 590), Vector2(1430, 900),
	Vector2(1040, 1060), Vector2(620, 960), Vector2(320, 1085), Vector2(0, 1110), Vector2(-340, 1030),
	Vector2(-640, 1130), Vector2(-1060, 1000), Vector2(-1420, 770), Vector2(-1550, 450), Vector2(-1630, 220)]
const LAGOON: Array[Vector2] = [Vector2(-290, -705), Vector2(-165, -718), Vector2(0, -655), Vector2(165, -718),
	Vector2(300, -705), Vector2(500, -490), Vector2(640, -200), Vector2(540, 60), Vector2(620, 270),
	Vector2(390, 340), Vector2(180, 240), Vector2(-40, 300), Vector2(-290, 350), Vector2(-540, 180),
	Vector2(-630, -110), Vector2(-540, -430), Vector2(-420, -610)]
## Islets: centre x, z, half size x, z, height. The first is the lagoon's.
const ISLETS: Array[Array] = [[20, -50, 150, 110, 7.0],
	[-2250, -720, 170, 110, 16.0], [-2120, 820, 140, 180, 20.0], [-2480, 260, 80, 60, 9.0],
	[2300, -800, 150, 130, 18.0], [2180, 760, 200, 120, 15.0], [2470, -230, 70, 80, 9.0],
	[-420, -1520, 190, 90, 14.0], [520, 1590, 200, 100, 16.0]]
## Sea stacks (steep rocks to fly round and hide behind): centre x, z, radius, height.
const STACKS: Array[Array] = [[-1980, -380, 40, 38.0], [-1900, 420, 32, 30.0], [1960, -420, 36, 34.0],
	[1930, 380, 44, 42.0], [-80, -1380, 38, 36.0], [140, 1420, 34, 28.0], [-260, 130, 30, 24.0]]
## Home plateaus: centre x, z, half size x, z. Both stand at `PLATEAU_HEIGHT`.
const PLATEAUS: Array[Array] = [[-1290, -10, 300, 300], [1285, 35, 280, 330]]
const PLATEAU_HEIGHT: float = 22.0
## Massifs: crest polyline, crest height, half width. Steep enough to block their cores.
const RIDGES: Array[Array] = [
	[[Vector2(-950, -200), Vector2(-800, -70), Vector2(-815, 150)], 100.0, 90.0],
	[[Vector2(820, -330), Vector2(925, -170)], 92.0, 90.0],
	[[Vector2(740, 160), Vector2(845, 240)], 76.0, 80.0]]
## Spurs and low ridges, the same shape: they break sight lines and split the fronts into lanes. Gaps between them are
## the ways through.
const SPURS: Array[Array] = [
	# The wide southern link: a broken spine splits it into a lagoon lane and a coast lane.
	[[Vector2(-480, 760), Vector2(-330, 800), Vector2(-190, 880)], 26.0, 62.0],
	[[Vector2(180, 860), Vector2(330, 790), Vector2(470, 800)], 24.0, 60.0],
	[[Vector2(-330, 470), Vector2(-190, 500)], 20.0, 50.0],
	[[Vector2(200, 450), Vector2(320, 520), Vector2(400, 480)], 24.0, 52.0],
	# A gully between the western massif and its southern spur, to fly low through.
	[[Vector2(-1000, 330), Vector2(-860, 350), Vector2(-690, 300)], 38.0, 52.0],
	# Arms running down from the massifs and the corner hills.
	[[Vector2(-840, -130), Vector2(-640, -210), Vector2(-570, -330)], 34.0, 55.0],
	[[Vector2(-1250, -620), Vector2(-1080, -540), Vector2(-990, -420)], 32.0, 65.0],
	[[Vector2(-1220, 480), Vector2(-1080, 590), Vector2(-960, 780)], 28.0, 70.0],
	[[Vector2(990, -760), Vector2(1090, -580), Vector2(1260, -500)], 36.0, 68.0],
	[[Vector2(920, -180), Vector2(790, -70), Vector2(690, -90)], 34.0, 50.0],
	[[Vector2(1070, 430), Vector2(1210, 530)], 30.0, 60.0],
	[[Vector2(620, 240), Vector2(740, 160)], 28.0, 50.0]]
## Hills: centre x, z, radius, height. Cover and high ground beside the capture points, never on a route's middle.
const HILLS: Array[Array] = [[-500, -870, 85, 38.0], [510, -870, 90, 36.0], [-250, 640, 45, 11.0],
	[330, 940, 90, 20.0], [-430, 930, 100, 22.0], [-880, -770, 80, 20.0], [900, 830, 110, 24.0],
	[-1470, -380, 90, 26.0], [1460, 380, 95, 28.0], [-980, 810, 70, 16.0],
	# Knolls on the plateaus' rims: cover for a base without taking its level ground.
	[-1540, 190, 55, 12.0], [-1140, -300, 60, 14.0], [1530, -200, 55, 13.0], [1120, 330, 65, 12.0],
	[-60, 460, 50, 10.0], [90, 930, 60, 13.0]]
## Bays bitten out of the outer coast and the lagoon: centre x, z, half size x, z.
const BAYS: Array[Array] = [[-210, 1150, 190, 170], [650, 1040, 120, 115], [-1700, 330, 170, 90],
	[1710, 190, 150, 100], [-1170, -960, 190, 130], [1180, -990, 130, 150], [-1230, 1010, 120, 100],
	[-330, 380, 90, 80]]
## Level ground under the capture points: height of each point of the plan (the homes sit on their plateaus), the
## radius that is flat and the radius where the natural ground is back.
const SITE_HEIGHTS: Array[float] = [22.0, 22.0, 10.0, 7.0, 10.0, 9.0, 8.0, 9.0, 6.0]
const SITE_FLAT: float = 80.0
const SITE_FADE: float = 190.0
## The coast's wobble in metres, and how much of it is left at the Narrows so the choke keeps its width.
const COAST_WOBBLE: float = 55.0
const NARROWS_WOBBLE: float = 0.2
const NARROWS: Vector2 = Vector2(0.0, -765.0)
## Metres between the points where the coast distance is worked out (blended between).
const COAST_STEP: float = 16.0
const SEA_FLOOR: float = -35.0
const LAGOON_FLOOR: float = -9.0


static func make(battlefield: BattlefieldStats, heightmap: HeightmapStats) -> TerrainHeights:
	var extent: Vector2 = battlefield.map_extent
	var map: TerrainHeights = TerrainHeights.create(-extent * 0.5, extent, heightmap.import_spacing,
			heightmap.min_height, heightmap.height_range, SEA_FLOOR)
	var plan: LevelPlan = IsthmusPlan.make()
	var wobble := _noise(11, 0.0035, 4)
	var wobble_z := _noise(12, 0.0035, 4)
	var roll := _noise(31, 0.0042, 3)
	var rough := _noise(47, 0.011, 4)
	var shore := _noise(59, 0.0022, 2)
	var coarse := _coast_grid(map.bounds())
	var outer := PackedVector2Array(OUTER)
	for iz: int in map.samples.y:
		for ix: int in map.samples.x:
			var at: Vector2 = map.origin + Vector2(ix, iz) * map.spacing
			var calm: float = lerpf(NARROWS_WOBBLE, 1.0, smoothstep(200.0, 550.0, at.distance_to(NARROWS)))
			var warped: Vector2 = at + Vector2(wobble.get_noise_2dv(at), wobble_z.get_noise_2dv(at)) \
					* COAST_WOBBLE * 2.0 * calm
			var d: float = _blend(coarse, map.bounds(), warped)
			var h: float
			if d <= 0.0:
				h = -minf(-d * 0.06, 5.0) - smoothstep(70.0, 450.0, -d) * (-SEA_FLOOR - 5.0)
				if Geometry2D.is_point_in_polygon(at, outer):
					h = maxf(h, LAGOON_FLOOR)
				h += rough.get_noise_2dv(at) * minf(-d * 0.03, 1.5)
				h = minf(h, -0.4)
			else:
				h = _land(at, d, plan, roll, rough, shore)
			for stack: Array in STACKS:
				var r: float = at.distance_to(Vector2(stack[0], stack[1])) / float(stack[2])
				if r < 1.6:
					var rock: float = float(stack[3]) * (1.0 - smoothstep(0.45, 1.15, r + rough.get_noise_2dv(at) * 0.35))
					h = maxf(h, lerpf(-6.0, rock, 1.0 - smoothstep(1.0, 1.3, r)))
			map.set_sample_height(ix, iz, h)
	return map


## The height of dry ground `d` metres inland.
static func _land(at: Vector2, d: float, plan: LevelPlan, roll: FastNoiseLite, rough: FastNoiseLite,
		shore: FastNoiseLite) -> float:
	var grain: float = rough.get_noise_2dv(at)
	# Gentle beaches in most places, low bluffs where the shore noise says so.
	var rise: float = lerpf(0.06, 0.3, smoothstep(0.05, 0.4, shore.get_noise_2dv(at)))
	var h: float = 0.3 + minf(d * rise, 6.5) + roll.get_noise_2dv(at) * 5.0 * smoothstep(20.0, 220.0, d)
	h = maxf(h, 0.5)
	var inland: float = smoothstep(0.0, 80.0, d)
	for hill: Array in HILLS:
		var r: float = at.distance_to(Vector2(hill[0], hill[1])) / float(hill[2])
		if r < 2.5:
			h += float(hill[3]) * exp(-r * r * 1.3) * (1.0 + grain * 0.45) * inland
	for ridge: Array in RIDGES + SPURS:
		var line: Array = ridge[0]
		var near: float = INF
		for i: int in line.size() - 1:
			near = minf(near, at.distance_to(Geometry2D.get_closest_point_to_segment(at, line[i], line[i + 1])))
		var across: float = near / float(ridge[2])
		if across < 2.8:
			h += float(ridge[1]) * exp(-across * across * 1.1) * (1.0 + grain * 0.55) * inland
	for plateau: Array in PLATEAUS:
		var r: float = ((at - Vector2(plateau[0], plateau[1])) / Vector2(plateau[2], plateau[3])).length()
		r += grain * 0.12
		var weight: float = (1.0 - smoothstep(0.92, 1.38, r)) * smoothstep(0.0, 110.0, d)
		h = lerpf(h, PLATEAU_HEIGHT + roll.get_noise_2dv(at) * 0.8, weight)
	for i: int in plan.points.size():
		var weight: float = (1.0 - smoothstep(SITE_FLAT, SITE_FADE, at.distance_to(plan.points[i]))) \
				* smoothstep(0.0, 45.0, d)
		if weight > 0.0:
			h = lerpf(h, SITE_HEIGHTS[i] + grain * 0.4, weight)
	return maxf(h, 0.3)


## Metres inland (+) or out to sea (-) from the nearest coast, before the wobble.
static func _coast_distance(at: Vector2, outer: PackedVector2Array, lagoon: PackedVector2Array) -> float:
	var d: float = minf(_inside_distance(at, outer), -_inside_distance(at, lagoon))
	for bay: Array in BAYS:
		var half := Vector2(bay[2], bay[3])
		var r: float = ((at - Vector2(bay[0], bay[1])) / half).length()
		d = minf(d, (r - 1.0) * minf(half.x, half.y))
	for islet: Array in ISLETS:
		var half := Vector2(islet[2], islet[3])
		var r: float = ((at - Vector2(islet[0], islet[1])) / half).length()
		d = maxf(d, (1.0 - r) * minf(half.x, half.y))
	return d


static func _inside_distance(at: Vector2, polygon: PackedVector2Array) -> float:
	var near: float = INF
	for i: int in polygon.size():
		var on: Vector2 = Geometry2D.get_closest_point_to_segment(at, polygon[i], polygon[(i + 1) % polygon.size()])
		near = minf(near, at.distance_squared_to(on))
	return sqrt(near) if Geometry2D.is_point_in_polygon(at, polygon) else -sqrt(near)


## `_coast_distance` over the map every `COAST_STEP` metres, as an image of floats.
static func _coast_grid(area: Rect2) -> Image:
	var outer := PackedVector2Array(OUTER)
	var lagoon := PackedVector2Array(LAGOON)
	var count := Vector2i((area.size / COAST_STEP).ceil()) + Vector2i.ONE
	var values := PackedFloat32Array()
	values.resize(count.x * count.y)
	for iz: int in count.y:
		for ix: int in count.x:
			values[iz * count.x + ix] = _coast_distance(area.position + Vector2(ix, iz) * COAST_STEP, outer, lagoon)
	return Image.create_from_data(count.x, count.y, false, Image.FORMAT_RF, values.to_byte_array())


static func _blend(grid: Image, area: Rect2, at: Vector2) -> float:
	var p: Vector2 = ((at - area.position) / COAST_STEP).clamp(Vector2.ZERO, Vector2(grid.get_size()) - Vector2(1.001, 1.001))
	var cell := Vector2i(p)
	var f: Vector2 = p - Vector2(cell)
	var top: float = lerpf(grid.get_pixel(cell.x, cell.y).r, grid.get_pixel(cell.x + 1, cell.y).r, f.x)
	var bottom: float = lerpf(grid.get_pixel(cell.x, cell.y + 1).r, grid.get_pixel(cell.x + 1, cell.y + 1).r, f.x)
	return lerpf(top, bottom, f.y)


static func _noise(noise_seed: int, frequency: float, octaves: int) -> FastNoiseLite:
	var noise := FastNoiseLite.new()
	noise.seed = noise_seed
	noise.frequency = frequency
	noise.fractal_octaves = octaves
	return noise
