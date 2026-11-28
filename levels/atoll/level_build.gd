class_name LevelBuild
extends RefCounted
## The heavy part of a heightmap level's load, on `WorkerThreadPool` tasks while frames keep drawing: the heightmap
## decode (`decode()`), then three chains that don't depend on each other (`run()`): the ground (light, then chunk mesh
## arrays), the shore field and the map grid. Engine objects are made on the main thread. Until `run()` returns nothing
## may write the heights or a stats resource, or touch the chunks, shore or grid: the level stays frozen. The grid is
## left unpublished (`MapGrid.publish()`).

## A chain of `run()` started or finished (`GROUND`, `SHORE`, `GRID`).
signal stage_started(stage: StringName)
signal stage_done(stage: StringName)

const GROUND: StringName = &"ground"
const SHORE: StringName = &"shore"
const GRID: StringName = &"grid"

## How long the grid chain took, microseconds (for the readout).
var grid_usec: int = 0

var _tree: SceneTree
var _threaded: bool = true
var _grid: MapGrid
var _grid_area: Callable
var _heights: TerrainHeights
## Tasks not yet waited for (id to true).
var _tasks: Dictionary = {}


## Without `threaded` (or on one core) the work runs on the main thread, a stage per frame.
func _init(tree: SceneTree, threaded: bool) -> void:
	_tree = tree
	_threaded = threaded and OS.get_processor_count() >= 2


## The saved map at `path` if it has `key`, else null, read by the resource loader's own thread (a load from a pool
## task leaks an object). A coroutine.
func load_bake(path: String, key: String) -> MapBake:
	if _threaded and MapCache.may_load(path, key) \
			and ResourceLoader.load_threaded_request(path, "", false, ResourceLoader.CACHE_MODE_IGNORE) == OK:
		while ResourceLoader.load_threaded_get_status(path) == ResourceLoader.THREAD_LOAD_IN_PROGRESS:
			await _tree.process_frame
		return MapCache.checked(ResourceLoader.load_threaded_get(path), key)
	await _tree.process_frame
	return MapCache.load_bake(path, key)


## Instead of `decode()` and `run()`: fills the same parts from `bake`, on the main thread. The grid is left
## unpublished. False if the bake doesn't fit (then nothing was touched).
func restore(bake: MapBake, chunks: TerrainChunks, shore: ShoreField, water: WaterStats, grid: MapGrid) -> bool:
	var heights: TerrainHeights = bake.heights
	shore.prepare(heights, water.field_texel, water.field_reach, water.field_settle)
	if not shore.restore(bake.shore_texels):
		return false
	shore.finish()
	chunks.restore(heights, bake)
	var grid_started: int = Time.get_ticks_usec()
	grid.restore(bake)
	grid_usec = Time.get_ticks_usec() - grid_started
	return true


## The built parts as a `MapBake`, right after `run()`.
func capture(key: String, heights: TerrainHeights, chunks: TerrainChunks, shore: ShoreField, grid: MapGrid) -> MapBake:
	var bake := MapBake.new()
	bake.key = key
	bake.heights = heights
	bake.meters = heights.decoded()
	chunks.capture(bake)
	bake.shore_texels = shore.texels()
	grid.capture(bake)
	return bake


## The map in `stats.source_path`, decoded, or null when it can't be read. A coroutine.
func decode(stats: HeightmapStats) -> TerrainHeights:
	_heights = null
	if _threaded:
		var task: int = _start(_decode.bind(stats), "Level heightmap")
		while not WorkerThreadPool.is_task_completed(task):
			await _tree.process_frame
		_wait(task)
	else:
		_decode(stats)
		await _tree.process_frame
	return _heights


## `chunks` has its sun set, `shore` and `grid` are in the tree and `grid.terrain` is `heights`. `grid_area` returns
## the area the grid covers and must only read. A coroutine.
func run(heights: TerrainHeights, chunks: TerrainChunks, shore: ShoreField, water: WaterStats, grid: MapGrid,
		grid_area: Callable) -> void:
	_grid = grid
	_grid_area = grid_area
	heights.prepare()
	chunks.begin(heights)
	shore.prepare(heights, water.field_texel, water.field_reach, water.field_settle)
	# Per chain: [stage, worker part, main thread part, task name].
	var chains: Array[Array] = [[GROUND, chunks.compute, chunks.finish, "Level ground"],
			[SHORE, shore.compute, shore.finish, "Level shore"], [GRID, _build_grid, Callable(), "Level map grid"]]
	if not _threaded:
		for chain: Array in chains:
			stage_started.emit(chain[0])
			await _tree.process_frame
			await _tree.process_frame
			(chain[1] as Callable).call()
			_end(chain)
		return
	var running: Dictionary = {}
	for chain: Array in chains:
		running[_start(chain[1], chain[3])] = chain
		stage_started.emit(chain[0])
	while not running.is_empty():
		await _tree.process_frame
		for task: int in running.keys():
			if WorkerThreadPool.is_task_completed(task):
				_wait(task)
				_end(running[task])
				running.erase(task)


## Blocks until no task is running: for a level leaving the tree mid-load, so none outlives what it writes.
func wait_all() -> void:
	for task: int in _tasks.keys():
		_wait(task)


func _end(chain: Array) -> void:
	if (chain[2] as Callable).is_valid():
		(chain[2] as Callable).call()
	stage_done.emit(chain[0])


## High priority: low-priority tasks only get a share of the pool's threads, so the chains could queue.
func _start(work: Callable, task_name: String) -> int:
	var task: int = WorkerThreadPool.add_task(work, true, task_name)
	_tasks[task] = true
	return task


## Every task must be waited for once, to free it.
func _wait(task: int) -> void:
	WorkerThreadPool.wait_for_task_completion(task)
	_tasks.erase(task)


func _decode(stats: HeightmapStats) -> void:
	if not FileAccess.file_exists(stats.source_path):
		return
	var map: TerrainHeights = HeightmapImport.load_file(stats.source_path, stats)
	if map != null:
		map.prepare()
	_heights = map


func _build_grid() -> void:
	var started: int = Time.get_ticks_usec()
	_grid.compute(_grid_area.call())
	grid_usec = Time.get_ticks_usec() - started
