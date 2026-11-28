class_name HeightmapReloader
extends Node
## Debug: the heightmap authoring loop (`docs/mechanics/heightmap.md`, "Authoring"). Watches the source PNG and, when it
## is saved, re-imports it into the level's `TerrainHeights` in place; only the chunks whose samples changed rebuild.
## `debug_heightmap_reload` re-imports by hand, `debug_heightmap_save` writes the current heights (brush edits
## included) back to the PNG, `debug_reference_layer` writes the Krita reference layers (`ReferenceLayer`). A PNG of a different size is refused: restart the level for that.

signal reloaded(area: Rect2)

## Folder, next to the heightmap PNG, that `debug_reference_layer` writes the Krita reference layers into. It holds a
## `.gdignore`, so Godot never imports what is in it.
const REFERENCE_FOLDER: String = "painting"
const MOTHERSHIP: MothershipStats = preload("res://tuning/mothership_default.tres")

var _heights: TerrainHeights
var _chunks: TerrainChunks
var _stats: HeightmapStats
var _battlefield: BattlefieldStats
var _plan: LevelPlan
var _mtime: int = 0
var _since_poll: float = 0.0


func setup(heights: TerrainHeights, chunks: TerrainChunks, stats: HeightmapStats, battlefield: BattlefieldStats,
		plan: LevelPlan) -> void:
	_battlefield = battlefield
	_plan = plan
	_heights = heights
	_chunks = chunks
	_stats = stats
	_mtime = FileAccess.get_modified_time(stats.source_path)


func _process(delta: float) -> void:
	_since_poll += delta
	if _since_poll < _stats.reload_poll_seconds:
		return
	_since_poll = 0.0
	var mtime: int = FileAccess.get_modified_time(_stats.source_path)
	if mtime != _mtime:
		_mtime = mtime
		reload()


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed(&"debug_heightmap_reload"):
		reload()
	elif event.is_action_pressed(&"debug_reference_layer"):
		var folder: String = _stats.source_path.get_base_dir().path_join(REFERENCE_FOLDER)
		var error: Error = ReferenceLayer.save(_heights, _battlefield, MOTHERSHIP, _plan, folder)
		print("Krita reference layers saved to %s (%s)" % [folder, error_string(error)])
	elif event.is_action_pressed(&"debug_heightmap_save"):
		var error: Error = HeightmapImport.save_file(_heights, _stats.source_path)
		_mtime = FileAccess.get_modified_time(_stats.source_path)
		print("Heightmap saved to %s (%s)" % [_stats.source_path, error_string(error)])


## Re-imports the PNG now. Returns the area that changed (empty when nothing did or the file was refused).
func reload() -> Rect2:
	var fresh: TerrainHeights = HeightmapImport.load_file(_stats.source_path, _stats)
	if fresh == null:
		return Rect2()
	if fresh.samples != _heights.samples or not is_equal_approx(fresh.spacing, _heights.spacing):
		push_warning("Heightmap: %s is %s samples at %s m, the level has %s at %s m. Restart the level to use it."
				% [_stats.source_path, fresh.samples, fresh.spacing, _heights.samples, _heights.spacing])
		return Rect2()
	var scaled: bool = not is_equal_approx(fresh.min_height, _heights.min_height) \
			or not is_equal_approx(fresh.height_range, _heights.height_range)
	var changed: Rect2i = _changed_samples(_heights.data, fresh.data, _heights.samples)
	if not changed.has_area() and not scaled:
		return Rect2()
	_heights.min_height = fresh.min_height
	_heights.height_range = fresh.height_range
	_heights.data = fresh.data
	var area: Rect2 = _heights.bounds()
	if not scaled:
		area = Rect2(_heights.origin + Vector2(changed.position) * _heights.spacing,
				Vector2(changed.size - Vector2i.ONE) * _heights.spacing)
	_chunks.changed(area)
	reloaded.emit(area)
	return area


## The box of samples that differ between two 16-bit maps of `samples` (empty for none). Whole rows are compared first,
## so only edited rows are walked sample by sample.
static func _changed_samples(old: PackedByteArray, fresh: PackedByteArray, samples: Vector2i) -> Rect2i:
	var first: Vector2i = samples
	var last := Vector2i(-1, -1)
	var stride: int = samples.x * 2
	for y: int in samples.y:
		var a: PackedByteArray = old.slice(y * stride, (y + 1) * stride)
		var b: PackedByteArray = fresh.slice(y * stride, (y + 1) * stride)
		if a == b:
			continue
		for x: int in samples.x:
			if a.decode_u16(x * 2) != b.decode_u16(x * 2):
				first = first.min(Vector2i(x, y))
				last = last.max(Vector2i(x, y))
	return Rect2i(first, last - first + Vector2i.ONE) if last.x >= 0 else Rect2i()
