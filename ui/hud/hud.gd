class_name Hud
extends CanvasLayer
## The in-match HUD: a `HudFrame` laid out by a `HudLayout` (`ui/hud/layouts/`), filled with `HudModule`s. It is a
## view: modules read the selection, units and camera and send nothing but camera jumps and orders through the
## issuer. Sizes come from `UiStats` (in base units); looks come from the project theme. Swap `layout` to move every
## module at once. A `strategy_layout` and a `flight_layout` make further HUDs for the strategy views and the first
## person; `show_mode` swaps between them with a glitch trace (`HudSwap`). The view HUDs share one scale (the
## smallest any of them needs to fit), so panels keep their size when the view changes.

enum Mode { RTS, STRATEGY, FLIGHT, PREPARATION }

@export var stats: UiStats
@export var layout: HudLayout
## The HUD of the strategy views (the bird's-eye view). None: the RTS HUD stays up in every view.
@export var strategy_layout: HudLayout
## The first-person HUD of an inhabited flyer. None: the RTS HUD stays up there too.
@export var flight_layout: HudLayout

## Mode to its HudFrame; modes without a layout have none and use the RTS one.
var _frames: Dictionary = {}
var _swap := HudSwap.new()
var _mode: Mode = Mode.RTS
## The armed map marker or landing zone; shared with the strategy views' controls.
var tools := StrategyTools.new()
## The operations map's view state; shared with the strategy views' controls.
var planner := OperationPlanner.new()
## The command buttons' link to the RTS controls (`RtsPlayer.bind_hud`).
var commands := HudCommands.new()
## The match's operations and squads, for the planning views.
var book := LiveOperationBook.new(self)

var _context: HudContext


## `area` is the part of the ground (x, z) the map covers.
func setup(selection: Selection, team: int, area: Rect2, rig: CameraRig) -> void:
	var context := HudContext.new()
	context.selection = selection
	context.team = team
	context.area = area
	context.rig = rig
	context.stats = stats
	context.tools = tools
	context.planner = planner
	context.commands = commands
	context.book = book
	_context = context
	_swap.name = "Swap"
	add_child(_swap)
	_swap.setup(stats)
	_build_frame(Mode.RTS, "Frame", layout, context)
	_build_frame(Mode.STRATEGY, "StrategyFrame", strategy_layout, context)
	_build_frame(Mode.FLIGHT, "FlightFrame", flight_layout, context)
	get_viewport().size_changed.connect(_fit_frames)
	_fit_frames()


## Swaps to the HUD of `mode`, tracing the outgoing modules out and the incoming ones in.
func show_mode(mode: Mode) -> void:
	var next: Mode = mode if _frames.has(mode) else Mode.RTS
	if next == _mode or not _frames.has(next):
		return
	_swap.run(_frames[_mode], 0.0)
	_swap.run(_frames[next], 1.0, stats.swap_delay)
	_mode = next


## Adds the preparation's HUD: its own book and planner, so the match's modules never see its plan. Returns its frame.
func add_preparation(prep_layout: HudLayout, preparation: Preparation, prep_book: OperationBook,
		prep_planner: OperationPlanner) -> HudFrame:
	var context := HudContext.new()
	context.selection = _context.selection
	context.team = _context.team
	context.area = _context.area
	context.rig = _context.rig
	context.stats = stats
	context.tools = tools
	context.commands = commands
	context.book = prep_book
	context.planner = prep_planner
	context.preparation = preparation
	_build_frame(Mode.PREPARATION, "PreparationFrame", prep_layout, context)
	_fit_frames()
	return _frames[Mode.PREPARATION]


## Drops the preparation's HUD at once.
func remove_preparation() -> void:
	var frame: HudFrame = _frames.get(Mode.PREPARATION)
	if frame == null:
		return
	_frames.erase(Mode.PREPARATION)
	_swap.snap(frame, false)
	frame.queue_free()
	if _mode == Mode.PREPARATION:
		_mode = Mode.RTS
		_swap.snap(_frames[Mode.RTS], false)
	_fit_frames()


## The screen rectangles the framed bands cover, so views can keep clear of them.
func band_rects() -> Array[Rect2]:
	return (_frames[_mode] as HudFrame).band_rects()


func _build_frame(mode: Mode, frame_name: String, frame_layout: HudLayout, context: HudContext) -> void:
	if frame_layout == null:
		return
	var frame := HudFrame.new()
	frame.name = frame_name
	add_child(frame)
	frame.build(frame_layout, context)
	_frames[mode] = frame
	frame.need_changed.connect(_fit_frames)
	if mode != Mode.RTS:
		_hide_once_measured(frame, mode)


## Hidden two frames after it is built, not at once: its wrapping labels first settle at their real widths, so the
## frame measures the room it needs with every module showing (a hidden HUD keeps its last measure, and a wrong one
## shrinks every view's HUD through the shared scale).
func _hide_once_measured(frame: HudFrame, mode: Mode) -> void:
	await get_tree().process_frame
	await get_tree().process_frame
	if is_instance_valid(frame) and _mode != mode:
		_swap.snap(frame, false)


## Scales the view HUDs by the one factor that fits them all; the preparation HUD (a planning screen) fits alone.
func _fit_frames() -> void:
	var shared: float = 1.0
	for mode: Mode in _frames:
		if mode != Mode.PREPARATION:
			shared = minf(shared, (_frames[mode] as HudFrame).fit_factor())
	for mode: Mode in _frames:
		var frame: HudFrame = _frames[mode]
		frame.fit(frame.fit_factor() if mode == Mode.PREPARATION else shared)
