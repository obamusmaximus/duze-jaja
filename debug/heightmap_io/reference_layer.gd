class_name ReferenceLayer
extends RefCounted
## Debug: the Krita reference layers (`docs/mechanics/heightmap.md`, "Reference layers"). Transparent PNGs with one
## pixel per height sample, laid over the painting on their own layers and never exported with it, so each can be
## shown on its own:
## - `ref_grid`: a lettered 500 m grid, the map edge, a scale bar, grey values with their heights, unit sizes.
## - `ref_plan`: the level's plan: capture points (central zone and base area), their links with walking times, named
##   places, airfields, mothership footprints and the spots units start at.
## - `ref_ranges`: how far carryalls fly from each mothership in a given time, and what the bases' sensors cover.
## Sizes and spots come from the data the game uses, so regenerate after changing them.

const GRID_STEP: float = 500.0
## Faint lines between the lettered ones.
const GRID_MINOR: float = 100.0
## A capture point's central zone and base area, radii in metres (design: `docs/brainstorm.md`, "Capture points").
const CAPTURE_RADIUS: float = 50.0
const BASE_RADIUS: float = 200.0
const CARRYALL_RINGS: Array[float] = [60.0, 90.0, 120.0]
## Loaded when a layer is drawn, never preloaded: a unit .tres preloaded from here can be compiled before the unit
## scripts and break their own preloads.
const CARRYALL_PATH: String = "res://tuning/unit_carryall.tres"
const GRUNT_PATH: String = "res://tuning/unit_trooper.tres"
const AIRFIELD: AirfieldStats = preload("res://tuning/airfield_default.tres")

const GRID_COLOR := Color(0.45, 0.75, 1.0, 0.75)
const MINOR_COLOR := Color(0.45, 0.75, 1.0, 0.22)
const EDGE_COLOR := Color(1.0, 0.25, 0.2, 1.0)
const POINT_COLOR := Color(1.0, 0.65, 0.1, 1.0)
const LINK_COLOR := Color(1.0, 0.85, 0.3, 0.75)
const PLACE_COLOR := Color(0.55, 1.0, 0.65, 1.0)
const BASE_COLOR := Color(0.35, 0.9, 1.0, 1.0)
const SHIP_COLOR := Color(1.0, 0.4, 1.0, 1.0)
const SPAWN_COLOR := Color(0.9, 0.9, 0.9, 1.0)
const HALO := Color(0.0, 0.0, 0.0, 0.85)
## Pixel size of one font dot.
const TEXT_SCALE: int = 2
const RULER_STEPS: int = 10

## A 5 x 7 pixel font: each glyph is seven rows of five bits, top row first.
const GLYPHS: Dictionary = {
	"0": [14, 17, 19, 21, 25, 17, 14], "1": [4, 12, 4, 4, 4, 4, 14], "2": [14, 17, 1, 2, 4, 8, 31],
	"3": [31, 2, 4, 2, 1, 17, 14], "4": [2, 6, 10, 18, 31, 2, 2], "5": [31, 16, 30, 1, 1, 17, 14],
	"6": [6, 8, 16, 30, 17, 17, 14], "7": [31, 1, 2, 4, 8, 8, 8], "8": [14, 17, 17, 14, 17, 17, 14],
	"9": [14, 17, 17, 15, 1, 2, 12],
	"A": [14, 17, 17, 31, 17, 17, 17], "B": [30, 17, 17, 30, 17, 17, 30], "C": [14, 17, 16, 16, 16, 17, 14],
	"D": [28, 18, 17, 17, 17, 18, 28], "E": [31, 16, 16, 30, 16, 16, 31], "F": [31, 16, 16, 30, 16, 16, 16],
	"G": [14, 17, 16, 23, 17, 17, 15], "H": [17, 17, 17, 31, 17, 17, 17], "I": [14, 4, 4, 4, 4, 4, 14],
	"J": [7, 2, 2, 2, 2, 18, 12], "K": [17, 18, 20, 24, 20, 18, 17], "L": [16, 16, 16, 16, 16, 16, 31],
	"M": [17, 27, 21, 21, 17, 17, 17], "N": [17, 17, 25, 21, 19, 17, 17], "O": [14, 17, 17, 17, 17, 17, 14],
	"P": [30, 17, 17, 30, 16, 16, 16], "Q": [14, 17, 17, 17, 21, 18, 13], "R": [30, 17, 17, 30, 20, 18, 17],
	"S": [15, 16, 16, 14, 1, 1, 30], "T": [31, 4, 4, 4, 4, 4, 4], "U": [17, 17, 17, 17, 17, 17, 14],
	"V": [17, 17, 17, 17, 17, 10, 4], "W": [17, 17, 17, 21, 21, 21, 10], "X": [17, 17, 10, 4, 10, 17, 17],
	"Y": [17, 17, 10, 4, 4, 4, 4], "Z": [31, 1, 2, 4, 8, 16, 31],
	"-": [0, 0, 0, 31, 0, 0, 0], "+": [0, 4, 4, 31, 4, 4, 0], "%": [24, 25, 2, 4, 8, 19, 3],
	".": [0, 0, 0, 0, 0, 12, 12], ",": [0, 0, 0, 0, 12, 4, 8], "(": [2, 4, 8, 8, 8, 4, 2],
	")": [8, 4, 2, 2, 2, 4, 8], "/": [0, 1, 2, 4, 8, 16, 0], ":": [0, 12, 12, 0, 12, 12, 0],
}


## The layers for `heights` by file name.
static func make(heights: TerrainHeights, battlefield: BattlefieldStats, ship: MothershipStats,
		plan: LevelPlan) -> Dictionary:
	return {"ref_grid.png": _grid_layer(heights, battlefield),
			"ref_plan.png": _plan_layer(heights, battlefield, ship, plan),
			"ref_ranges.png": _ranges_layer(heights, battlefield)}


## Writes the layers into `folder` (made if missing, with a `.gdignore`).
static func save(heights: TerrainHeights, battlefield: BattlefieldStats, ship: MothershipStats, plan: LevelPlan,
		folder: String) -> Error:
	var error: Error = DirAccess.make_dir_recursive_absolute(folder)
	if error != OK:
		return error
	if not FileAccess.file_exists(folder.path_join(".gdignore")):
		FileAccess.open(folder.path_join(".gdignore"), FileAccess.WRITE)
	var layers: Dictionary = make(heights, battlefield, ship, plan)
	for file: String in layers:
		error = (layers[file] as Image).save_png(folder.path_join(file))
		if error != OK:
			return error
	return OK


static func _blank(heights: TerrainHeights) -> Image:
	return Image.create(heights.samples.x, heights.samples.y, false, Image.FORMAT_RGBA8)


static func _grid_layer(heights: TerrainHeights, battlefield: BattlefieldStats) -> Image:
	var image: Image = _blank(heights)
	var map: Rect2 = heights.bounds()
	for axis: int in 2:
		var at: float = GRID_MINOR
		while at < map.size[axis]:
			var major: bool = is_zero_approx(fposmod(at, GRID_STEP))
			var pixel: int = roundi(at / heights.spacing)
			var line := Rect2i(pixel, 0, 1, image.get_height()) if axis == 0 else Rect2i(0, pixel, image.get_width(), 1)
			_fill(image, line, GRID_COLOR if major else MINOR_COLOR)
			at += GRID_MINOR
	# Sectors: letters west to east, numbers north to south, counted from the map's north-west corner.
	var cell: int = roundi(GRID_STEP / heights.spacing)
	for column: int in ceili(map.size.x / GRID_STEP):
		_text(image, Vector2i(column * cell + cell / 2 - 5, 6), String.chr(65 + column), GRID_COLOR)
	for row: int in ceili(map.size.y / GRID_STEP):
		_text(image, Vector2i(6, row * cell + cell / 2 - 7), "%d" % (row + 1), GRID_COLOR)
	_frame(image, heights, map, EDGE_COLOR)
	_frame(image, heights, Rect2(-battlefield.map_extent * 0.5, battlefield.map_extent), EDGE_COLOR)
	_scale_bar(image, heights)
	_ruler(image, heights)
	return image


static func _plan_layer(heights: TerrainHeights, battlefield: BattlefieldStats, ship: MothershipStats,
		plan: LevelPlan) -> Image:
	var image: Image = _blank(heights)
	var walk: float = (load(GRUNT_PATH) as UnitStats).speed
	for link: Vector2i in plan.links:
		var a: Vector2 = plan.points[link.x]
		var b: Vector2 = plan.points[link.y]
		var gap: Vector2 = (b - a).normalized() * CAPTURE_RADIUS
		_line(image, heights, a + gap, b - gap, LINK_COLOR, 18.0)
		_label(image, heights, a.lerp(b, 0.5), "%dM %dS" % [roundi(a.distance_to(b)),
				roundi(a.distance_to(b) / walk)], LINK_COLOR)
	for i: int in plan.points.size():
		_circle(image, heights, plan.points[i], CAPTURE_RADIUS, POINT_COLOR, 0.0)
		_circle(image, heights, plan.points[i], BASE_RADIUS, POINT_COLOR, 24.0)
		_cross(image, heights, plan.points[i], POINT_COLOR)
		_label(image, heights, plan.points[i] + Vector2(0.0, -CAPTURE_RADIUS - 24.0), plan.point_names[i], POINT_COLOR)
	for place: String in plan.places:
		_label(image, heights, plan.places[place], place, PLACE_COLOR)
	for spot: Vector2 in [battlefield.airfield_west, battlefield.airfield_east]:
		var deck: Rect2 = Airfield.footprint(AIRFIELD, spot)
		_frame(image, heights, deck, BASE_COLOR)
		_label(image, heights, Vector2(spot.x, deck.end.y + 20.0), "AIRFIELD", BASE_COLOR)
	var prow: float = ship.beam * ship.prow_ratio
	var size := Vector2(ship.beam, ship.hull_length + prow)
	for side: float in [-1.0, 1.0]:
		var centre := Vector2(side * battlefield.mothership_standoff, -prow * 0.5)
		_frame(image, heights, Rect2(centre - size * 0.5, size), SHIP_COLOR)
		_label(image, heights, centre + Vector2(0.0, size.y * 0.5 + 30.0), "MOTHERSHIP", SHIP_COLOR)
	for start: Array in [["F", battlefield.flyers_west], ["F", battlefield.flyers_east],
			["C", battlefield.carryalls_west], ["C", battlefield.carryalls_east],
			["X", battlefield.explorer_west], ["X", battlefield.explorer_east]]:
		_cross(image, heights, start[1], SPAWN_COLOR)
		_text(image, _to_pixel(heights, start[1]) + Vector2i(7, -7), start[0], SPAWN_COLOR)
	_text(image, Vector2i(30, 30), "LINKS: METRES, GRUNT WALK SECONDS. RINGS: CAPTURE %dM, BASE %dM" \
			% [int(CAPTURE_RADIUS), int(BASE_RADIUS)], POINT_COLOR)
	_text(image, Vector2i(30, 52), "START SPOTS: F FLYERS, C CARRYALLS, X EXPLORER (KEEP X FLAT)", SPAWN_COLOR)
	return image


static func _ranges_layer(heights: TerrainHeights, battlefield: BattlefieldStats) -> Image:
	var image: Image = _blank(heights)
	var carry: float = (load(CARRYALL_PATH) as UnitStats).speed
	for side: float in [-1.0, 1.0]:
		var ship := Vector2(side * battlefield.mothership_standoff, 0.0)
		for seconds: float in CARRYALL_RINGS:
			var radius: float = seconds * carry
			_circle(image, heights, ship, radius, SHIP_COLOR, 32.0)
			_label(image, heights, ship + Vector2.from_angle((PI if side > 0.0 else 0.0) - side * 0.34) * radius,
					"%dS" % int(seconds), SHIP_COLOR)
	for spot: Vector2 in [battlefield.airfield_west, battlefield.airfield_east]:
		_circle(image, heights, spot, AIRFIELD.sensor_range, BASE_COLOR, 0.0)
		_label(image, heights, spot + Vector2(0.0, -AIRFIELD.sensor_range - 14.0), "AIRFIELD SENSOR", BASE_COLOR)
	_text(image, Vector2i(30, 74), "MAGENTA RINGS: CARRYALL FLIGHT TIME FROM EACH MOTHERSHIP", SHIP_COLOR)
	return image


static func _to_pixel(heights: TerrainHeights, point: Vector2) -> Vector2i:
	return Vector2i(((point - heights.origin) / heights.spacing).round())


static func _fill(image: Image, area: Rect2i, color: Color) -> void:
	var clipped: Rect2i = area.intersection(Rect2i(Vector2i.ZERO, image.get_size()))
	if clipped.has_area():
		image.fill_rect(clipped, color)


## A two-pixel dot with its top left at `at`.
static func _dot(image: Image, at: Vector2i, color: Color) -> void:
	_fill(image, Rect2i(at, Vector2i(2, 2)), color)


static func _frame(image: Image, heights: TerrainHeights, area: Rect2, color: Color) -> void:
	var a: Vector2i = _to_pixel(heights, area.position)
	var b: Vector2i = _to_pixel(heights, area.end)
	for edge: Rect2i in [Rect2i(a.x, a.y, b.x - a.x, 2), Rect2i(a.x, b.y - 2, b.x - a.x, 2),
			Rect2i(a.x, a.y, 2, b.y - a.y), Rect2i(b.x - 2, a.y, 2, b.y - a.y)]:
		_fill(image, edge, color)


## A line from `a` to `b`, dashed every `dash` metres (0: solid).
static func _line(image: Image, heights: TerrainHeights, a: Vector2, b: Vector2, color: Color, dash: float) -> void:
	var length: float = a.distance_to(b)
	var steps: int = maxi(1, ceili(length / heights.spacing))
	for i: int in steps + 1:
		var along: float = length * i / steps
		if dash <= 0.0 or fposmod(along, dash * 2.0) < dash:
			_dot(image, _to_pixel(heights, a.lerp(b, float(i) / steps)), color)


static func _circle(image: Image, heights: TerrainHeights, centre: Vector2, radius: float, color: Color,
		dash: float) -> void:
	var steps: int = maxi(64, ceili(TAU * radius / heights.spacing * 1.2))
	for i: int in steps:
		if dash <= 0.0 or fposmod(TAU * radius * i / steps, dash * 2.0) < dash:
			_dot(image, _to_pixel(heights, centre + Vector2.from_angle(TAU * i / steps) * radius), color)


static func _cross(image: Image, heights: TerrainHeights, at: Vector2, color: Color) -> void:
	var p: Vector2i = _to_pixel(heights, at)
	_fill(image, Rect2i(p.x - 5, p.y - 1, 12, 2), color)
	_fill(image, Rect2i(p.x, p.y - 6, 2, 12), color)


## A 500 m bar with ticks every 100 m, and a unit's and a squad's size, in the lower left.
static func _scale_bar(image: Image, heights: TerrainHeights) -> void:
	var start := Vector2i(40, image.get_height() - 40)
	var length: int = roundi(500.0 / heights.spacing)
	_fill(image, Rect2i(start, Vector2i(length, 3)), Color.WHITE)
	for i: int in 6:
		_fill(image, Rect2i(start.x + roundi(i * 100.0 / heights.spacing), start.y - 8, 2, 11), Color.WHITE)
	_text(image, start + Vector2i(0, -28), "500 M. 1 PIXEL IS %d M" % roundi(heights.spacing), Color.WHITE)


## Grey patches down the right edge: each says the grey (percent) and the height it stands for, sea level marked.
## Paint with these values in Krita, or sample them with the picker.
static func _ruler(image: Image, heights: TerrainHeights) -> void:
	var patch: int = 24
	var x0: int = image.get_width() - 190
	var y0: int = image.get_height() - (RULER_STEPS + 1) * (patch + 3) - 20
	for i: int in RULER_STEPS + 1:
		var grey: float = float(i) / RULER_STEPS
		var y: int = y0 + i * (patch + 3)
		_fill(image, Rect2i(x0 - 2, y - 2, patch + 4, patch + 4), Color.WHITE)
		_fill(image, Rect2i(x0, y, patch, patch), Color(grey, grey, grey, 1.0))
		_text(image, Vector2i(x0 + patch + 10, y + 5), "%d%% %+dM" % [roundi(grey * 100.0),
				roundi(heights.min_height + grey * heights.height_range)], Color.WHITE)
	var sea: float = clampf(-heights.min_height / heights.height_range, 0.0, 1.0)
	_text(image, Vector2i(x0 - 30, y0 - 24), "SEA %d%%" % roundi(sea * 100.0), GRID_COLOR)


## Text centred on a spot in the world.
static func _label(image: Image, heights: TerrainHeights, at: Vector2, text: String, color: Color) -> void:
	_text(image, _to_pixel(heights, at) - Vector2i(text.length() * 3 * TEXT_SCALE, 4 * TEXT_SCALE), text, color)


## Text with its top left at `at`, outlined in black so it reads on any grey.
static func _text(image: Image, at: Vector2i, text: String, color: Color) -> void:
	for halo: bool in [true, false]:
		var x: int = at.x
		for character: String in text.to_upper():
			if GLYPHS.has(character):
				var rows: Array = GLYPHS[character]
				for row: int in 7:
					for column: int in 5:
						if (int(rows[row]) >> (4 - column)) & 1 == 1:
							var dot := Rect2i(x + column * TEXT_SCALE, at.y + row * TEXT_SCALE, TEXT_SCALE, TEXT_SCALE)
							_fill(image, dot.grow(1 if halo else 0), HALO if halo else color)
			x += 6 * TEXT_SCALE
