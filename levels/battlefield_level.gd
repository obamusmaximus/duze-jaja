@abstract
class_name BattlefieldLevel
extends MatchLevel
## A heightmap battlefield (`battlefield.md`): a full-size sea, the terrain from the level's heightmap PNG (opened from
## a saved `MapBake` while that matches, `heightmap.md`), a hovering mothership per team with its decks, an airfield
## per team, capture points, the economy and operations, the strategy and cockpit views, and match trials
## (`TrialSetup`). A level gives its name, plan, openings and first draft; its sizes and spots are its
## `BattlefieldStats`.

const CAPTURE_STATS: CaptureStats = preload("res://tuning/capture_default.tres")
const OPERATION_STATS: OperationStats = preload("res://tuning/operation_default.tres")
const BIRDS_EYE_STATS: BirdsEyeStats = preload("res://tuning/birds_eye_default.tres")
const AIRFIELD_STATS: AirfieldStats = preload("res://tuning/airfield_default.tres")
const MATCH_STATS: MatchStats = preload("res://tuning/match_default.tres")
const ECONOMY_STATS: EconomyStats = preload("res://tuning/economy_default.tres")
## Margin round the dry land that the map grid covers, metres.
const LAND_MARGIN: float = 24.0
## The loading screen's rows, in order.
const LOADING_STAGES: Array[Array] = [[&"heights", "Terrain data"], [LevelBuild.GROUND, "Ground and light"],
	[LevelBuild.SHORE, "Shoreline"], [LevelBuild.GRID, "Map grid"], [&"deploy", "Deployment"]]

@export var battlefield: BattlefieldStats
@export var heightmap: HeightmapStats

var economy: Economy
var production: Production
var fleet: CarryallFleet
var explorer_yard: ExplorerYard
var map_markers: MapMarkers
var captures: CapturePoints
## The commanders' operations and their runner (`operations.md`).
var operations: Operations
var guard_supply: GuardSupply
var strategy_control: StrategyControl
## The match trial being played and how it is won (`TrialSetup` fills them); null in the normal play mode.
var trial: MatchTrial
var rules: MatchRules
## The trial's AI commanders, team to `AiCommander` (`ai.md`).
var ai_commanders: Dictionary = {}
## The capture points and their lattice, for the operations map's route helper.
var level_plan: LevelPlan
var squads: SquadRegistry
var heights: TerrainHeights
var birds_eye: BirdsEye
var views: ViewSwitcher
var cockpit: CockpitView
var shore: ShoreField

var _dirty: bool = false
var _grid_started_usec: int = 0
## How long computing the grid took during the load, microseconds.
var _grid_usec: int = 0
var _build: LevelBuild

@onready var _chunks: TerrainChunks = $TerrainChunks
@onready var _water: WaterBody = $Water
@onready var _light: WorldLight = $WorldLight
@onready var _readout: BattlefieldReadout = $BattlefieldReadout


## The name on the loading screen.
@abstract func _level_title() -> String


## Where the capture points go (also drawn on the Krita reference layers).
@abstract func make_plan() -> LevelPlan


## The opening plans a trial is played with, in team order.
@abstract func trial_plans() -> Array[OpeningPlan]


## A generated first draft of the land, for when the level's PNG can't be read.
@abstract func _make_draft() -> TerrainHeights


## The opening plans an AI commander picks from for `team`; by default the team's own hand-written one.
func ai_openings(team: int) -> Array[OpeningPlan]:
	var out: Array[OpeningPlan] = [trial_plans()[team]]
	return out


## Loads over several frames behind a `LoadingScreen`, with the level frozen until the build is done, so nothing ticks
## or draws from a half-made map and a match always starts from the same state. `loaded` ends it.
func _ready() -> void:
	var screen := LoadingScreen.new()
	screen.name = "LoadingScreen"
	add_child(screen)
	screen.setup(hud.stats, _level_title(), LOADING_STAGES)
	var mode_before: ProcessMode = process_mode
	process_mode = Node.PROCESS_MODE_DISABLED
	screen.begin(&"heights")
	await screen.drawn()
	battlefield.changed.connect(func() -> void: _dirty = true)
	var lamps := LampField.new()
	lamps.name = "LampField"
	add_child(lamps)
	_water.stats.changed.connect(_cover_seabed)
	_apply_size() # Sizes the sea first, so the chunks it covers are never built.
	_chunks.set_sun(_light.sun())
	shore = ShoreField.new()
	shore.name = "ShoreField"
	add_child(shore)
	await _load_map(screen)
	screen.begin(&"deploy")
	await screen.drawn()
	_wire_map()
	if TerrainEditMode.take_request():
		var edit := TerrainEditMode.new()
		edit.name = "TerrainEditMode"
		add_child(edit)
		edit.setup(heights, _chunks, heightmap, battlefield, make_plan())
	if OS.is_debug_build():
		add_to_group(&"terrain_edit_host")
		add_to_group(&"test_unit_host")
	_build_economy()
	var trial_asked: bool = MatchTrial.take_request()
	process_mode = mode_before
	await super()
	var spots: Array[Vector2] = airfield_spots()
	BaseLayout.build_airfields(self, spots, AIRFIELD_STATS, map, units)
	BaseLayout.build_deck_pads(self, spots.size() + 1, AIRFIELD_STATS, units, production, explorer_yard)
	BaseLayout.add_base_sensors(get_tree(), vision)
	_build_capture_points() # Needs vision, which finds the bubbles.
	add_to_group(&"trial_host")
	_build_views()
	camera_rig.focus_on(ground_spot(battlefield.airfield_west), true)
	if trial_asked:
		var setup := TrialSetup.new()
		setup.name = "TrialSetup"
		add_child(setup)
		setup.start(self)
	screen.complete(&"deploy")
	_finish_loading()
	screen.finish()


## The saved map if it still matches what it was made from; otherwise it is built here and saved (`MapCache`).
func _load_map(screen: LoadingScreen) -> void:
	_build = LevelBuild.new(get_tree(), battlefield.threaded_load)
	var bake_path: String = MapCache.path_for(heightmap)
	var bake_key: String = _bake_key()
	var bake: MapBake = await _build.load_bake(bake_path, bake_key)
	if bake != null and _build.restore(bake, _chunks, shore, _water.stats, map):
		heights = bake.heights
		map.terrain = heights
		for stage: Array in LOADING_STAGES.slice(0, -1):
			screen.complete(stage[0])
	else:
		heights = await _build.decode(heightmap)
		if heights == null:
			heights = _first_draft()
			bake_key = "" # No map read, so nothing to save: the next run reads and bakes the PNG.
		screen.complete(&"heights")
		map.terrain = heights
		_build.stage_started.connect(screen.begin)
		_build.stage_done.connect(screen.complete)
		await _build.run(heights, _chunks, shore, _water.stats, map, _grid_area)
		if not bake_key.is_empty():
			print("Level: the baked map was missing or out of date; built it and saving it to %s." % bake_path)
			var error: Error = MapCache.save_bake(_build.capture(bake_key, heights, _chunks, shore, map), bake_path)
			if error != OK:
				push_warning("Level: could not save the baked map to %s (%s)." % [bake_path, error_string(error)])
	_grid_usec = _build.grid_usec


## Map changes reach the grid, the shore and the views; the light reaches the ground and the sea.
func _wire_map() -> void:
	_chunks.changed_area.connect(map.resample)
	_chunks.changed_area.connect(shore.mark_changed)
	map.cells_changed.connect(_on_grid_built)
	_light.applied.connect(func() -> void:
		_chunks.set_sun(_light.sun())
		_water.set_light(_light.stats))
	var day_night := DayNightToggle.new()
	add_child(day_night)
	day_night.setup(_light)
	_water.set_shore_field(shore)
	_water.set_light(_light.stats)


## What a saved map of this level must have been made from. The sea is sized and the sun set by now.
func _bake_key() -> String:
	return MapCache.key(heightmap, map.stats, _water.stats, _light.sun(),
			[_seabed_cover(), _seabed_cover_level(), LAND_MARGIN])


func _exit_tree() -> void:
	if _build != null:
		_build.wait_all()


func _physics_process(_delta: float) -> void:
	if _dirty:
		_dirty = false
		_apply_size()


## The banks, the squad registry, the carryall fleet and the production lines (a line per bay of each team's
## mothership). Made before the HUD binds so its modules find them by group; orders reach them through the issuer.
func _build_economy() -> void:
	var teams: Array[int] = []
	var line_counts: Dictionary = {}
	for node: Node in get_tree().get_nodes_in_group(&"motherships"):
		var ship: Mothership = node as Mothership
		teams.append(ship.team)
		line_counts[ship.team] = ship.stats.production_bays
	economy = Economy.new()
	economy.name = "Economy"
	economy.stats = ECONOMY_STATS
	add_child(economy)
	economy.setup(teams)
	squads = SquadRegistry.new()
	squads.name = "Squads"
	squads.stats = issuer.stats
	issuer.squads = squads
	add_child(squads)
	fleet = CarryallFleet.new()
	fleet.name = "Carryalls"
	add_child(fleet)
	fleet.setup(units, squads)
	production = Production.new()
	production.name = "Production"
	add_child(production)
	production.setup(economy, squads, fleet, units, line_counts)
	issuer.production = production
	explorer_yard = ExplorerYard.new()
	explorer_yard.name = "ExplorerYard"
	add_child(explorer_yard)
	explorer_yard.setup(economy, squads, units) # Its pads come once the motherships' decks do.
	issuer.explorers = explorer_yard
	map_markers = MapMarkers.new()
	map_markers.name = "MapMarkers"
	map_markers.max_per_team = issuer.stats.max_markers
	add_child(map_markers)
	issuer.markers = map_markers


## The bird's-eye view with its own camera rig, the switcher between it and the RTS view, the cockpit and the
## strategist's controls.
func _build_views() -> void:
	birds_eye = BirdsEye.new()
	birds_eye.name = "BirdsEye"
	birds_eye.stats = BIRDS_EYE_STATS
	add_child(birds_eye)
	birds_eye.setup(camera_bounds, camera_yaw, _water, _light, _chunks)
	views = ViewSwitcher.new()
	views.name = "ViewSwitcher"
	add_child(views)
	views.setup(BIRDS_EYE_STATS, camera_rig, birds_eye, _light, player)
	views.view_changed.connect(func(view: ViewSwitcher.View) -> void:
		hud.show_mode(Hud.Mode.RTS if view == ViewSwitcher.View.RTS else Hud.Mode.STRATEGY))
	cockpit = CockpitView.new()
	cockpit.name = "CockpitView"
	add_child(cockpit)
	cockpit.setup(PLAYER_TEAM, selection, issuer, views, camera_rig, _light)
	cockpit.entering.connect(hud.show_mode.bind(Hud.Mode.FLIGHT))
	cockpit.leaving.connect(hud.show_mode.bind(Hud.Mode.RTS))
	strategy_control = StrategyControl.new()
	strategy_control.name = "StrategyControl"
	add_child(strategy_control)
	strategy_control.setup(PLAYER_TEAM, selection, issuer, map_markers, hud.tools, views, heights, hud.planner,
			captures, level_plan, squads)


## With no readable source PNG: the generated draft, written there on the first run to open in Krita.
func _first_draft() -> TerrainHeights:
	var draft: TerrainHeights = _make_draft()
	if not FileAccess.file_exists(heightmap.source_path):
		HeightmapImport.save_file(draft, heightmap.source_path)
	return draft


## The grid is land only, so it covers the dry samples' bounding box (plus a margin) and nothing more.
func _grid_area() -> Rect2:
	var first: Vector2i = heights.samples
	var last := Vector2i(-1, -1)
	for iz: int in heights.samples.y:
		for ix: int in heights.samples.x:
			if heights.sample_height(ix, iz) > MapGrid.SEA_LEVEL:
				first = first.min(Vector2i(ix, iz))
				last = last.max(Vector2i(ix, iz))
	if last.x < 0:
		return heights.bounds()
	var land := Rect2(heights.origin + Vector2(first) * heights.spacing, Vector2(last - first) * heights.spacing)
	return land.grow(LAND_MARGIN).intersection(heights.bounds())


## The grid was computed with the rest of the level (`LevelBuild`). The readout's time is that plus publishing.
func _build_map() -> void:
	_grid_started_usec = Time.get_ticks_usec() - _grid_usec
	map.publish()


## The level's plan as capture points (`capture.md`), the operations that use them, and what the local player sees.
func _build_capture_points() -> void:
	captures = CapturePoints.new()
	captures.name = "CapturePoints"
	add_child(captures)
	captures.setup(units, vision, heights, CAPTURE_STATS)
	level_plan = make_plan()
	for i: int in level_plan.points.size():
		captures.add(level_plan.point_names[i], Vector2(level_plan.points[i]))
	issuer.captures = captures
	units.captures = captures
	operations = Operations.new()
	operations.name = "Operations"
	add_child(operations)
	operations.setup(units, issuer, squads, captures, OPERATION_STATS)
	guard_supply = GuardSupply.new()
	guard_supply.name = "GuardSupply"
	add_child(guard_supply)
	guard_supply.setup(units, squads, operations, captures, production, issuer, MATCH_STATS)
	var view := CaptureView.new()
	view.name = "CaptureView"
	add_child(view)
	view.setup(captures, heights, PLAYER_TEAM)
	_chunks.changed_area.connect(view.mark_changed)


func mothership_of(team: int) -> Mothership:
	for node: Node in get_tree().get_nodes_in_group(&"motherships"):
		if (node as Mothership).team == team:
			return node as Mothership
	return null


## A point on the ground (or the sea's surface) at `at` (x, z).
func ground_spot(at: Vector2) -> Vector3:
	return Vector3(at.x, maxf(heights.height_at(at.x, at.y), 0.0), at.y)


## Each team's airfield (x, z), in team order.
func airfield_spots() -> Array[Vector2]:
	return [battlefield.airfield_west, battlefield.airfield_east]


## The map, the camera bounds, the sea, the shore and the motherships follow the stats.
func _apply_size() -> void:
	var extent: Vector2 = battlefield.map_extent
	map_area = Rect2(-extent * 0.5, extent)
	camera_bounds = map_area.grow(-50.0)
	map.air.bounds = map_area
	_water.set_size(extent + Vector2(400.0, 400.0))
	_cover_seabed()
	camera_rig.get_camera().far = maxf(1000.0, extent.length() * 1.5)
	_place_motherships()
	_readout.grid_cells = 0


## Tells the terrain where the sea hides it, so it draws no seabed there.
func _cover_seabed() -> void:
	_chunks.set_water_cover(_seabed_cover(), _seabed_cover_level())


## The sea's rectangle (x, z), and the lowest its surface dips.
func _seabed_cover() -> Rect2:
	var centre := Vector2(_water.global_position.x, _water.global_position.z)
	return Rect2(centre - _water.size * 0.5, _water.size)


func _seabed_cover_level() -> float:
	return _water.global_position.y - _water.max_trough()


## Each mothership hovers at its side of the map (team 0 west, 1 east), its long side to the land: the bow points to
## -z for both, so the west one shows its starboard side and the east one its port side.
func _place_motherships() -> void:
	for node: Node in get_tree().get_nodes_in_group(&"motherships"):
		var ship: Mothership = node as Mothership
		var side: float = -1.0 if ship.team == 0 else 1.0
		ship.place(Vector3(side * battlefield.mothership_standoff, battlefield.mothership_altitude, 0.0))


func _on_grid_built(area: Rect2, _opened: bool) -> void:
	if _readout.grid_cells == 0: # The first is the whole grid; later ones are changes to it.
		_readout.grid_cells = int(area.size.x * area.size.y / pow(map.stats.cell_size, 2.0))
	_readout.grid_build_ms = float(Time.get_ticks_usec() - _grid_started_usec) / 1000.0
