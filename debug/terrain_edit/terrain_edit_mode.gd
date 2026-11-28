class_name TerrainEditMode
extends Node
## Debug: terrain edit mode (`docs/mechanics/heightmap.md`, "Terrain edit mode"). A level loaded in it gets the
## authoring tools, which a normal run leaves out: the PNG watched and re-imported as it is saved (`HeightmapReloader`,
## with its reload, save and reference layer keys), the brush (`HeightmapBrush`) and the height bands (`HeightBands`).
## Asked for by the pause menu (`TerrainEditButton`) or by starting the game with `-- --terrain-edit`; the next level
## load takes the request, so any other reload goes back to normal.

## The command line argument (after `--`) that starts the game in this mode.
const ARGUMENT: String = "--terrain-edit"

static var _requested: bool = false
static var _argument_read: bool = false


static func request(wanted: bool = true) -> void:
	_requested = wanted


## Whether the level loading now should be in edit mode; clears the request. Call once per load, in debug builds.
static func take_request() -> bool:
	if not _argument_read:
		_argument_read = true
		_requested = _requested or OS.get_cmdline_user_args().has(ARGUMENT)
	var asked: bool = _requested and OS.is_debug_build()
	_requested = false
	return asked


func setup(heights: TerrainHeights, chunks: TerrainChunks, stats: HeightmapStats, battlefield: BattlefieldStats,
		plan: LevelPlan) -> void:
	add_to_group(&"terrain_edit")
	var reloader := HeightmapReloader.new()
	reloader.name = "HeightmapReloader"
	add_child(reloader)
	reloader.setup(heights, chunks, stats, battlefield, plan)
	var brush := HeightmapBrush.new()
	brush.name = "HeightmapBrush"
	add_child(brush)
	brush.setup(heights, chunks, stats)
	var bands := HeightBands.new()
	bands.name = "HeightBands"
	add_child(bands)
	bands.setup(chunks, stats)
	_add_banner(stats)


## A line at the top of the screen saying which mode this is and what its keys are.
func _add_banner(stats: HeightmapStats) -> void:
	var layer := CanvasLayer.new()
	layer.layer = 91
	add_child(layer)
	var label := Label.new()
	label.theme_type_variation = &"LabelCaption"
	var panel := PanelContainer.new() # So it reads over pale ground and the height bands.
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	panel.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP)
	panel.grow_horizontal = Control.GROW_DIRECTION_BOTH
	panel.offset_top = UiTokens.px(2)
	label.text = "TERRAIN EDIT  %s   %s BRUSH   %s HEIGHT BANDS   %s RE-IMPORT   %s SAVE PNG   %s REFERENCE" % [
			stats.source_path.get_file(), KeyBindings.short_text(&"debug_brush_toggle"),
			KeyBindings.short_text(&"debug_height_bands"), KeyBindings.short_text(&"debug_heightmap_reload"),
			KeyBindings.short_text(&"debug_heightmap_save"), KeyBindings.short_text(&"debug_reference_layer")]
	panel.add_child(label)
	layer.add_child(panel)
