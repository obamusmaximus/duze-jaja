class_name UiStats
extends Resource
## Tunable sizes of the HUD (ui/hud/), held by the Hud (tuning/ui_default.tres) and read by its frame and modules.
## Sizes are in base units (`UiTokens.UNIT` pixels at the 1920x1080 base size), so everything stays on the grid.
## Colours, the unit, the border weight and the type scale are the style guide's and live in `UiTokens`. Where
## modules sit is the HUD layout's (`HudLayout`), not a number.

## The settings tuned most: first in the tuning panel, highlighted.
const KEY: Array[StringName] = [&"points_per_px", &"minimap_units", &"selection_width_units", &"command_panel_units",
	&"readout_rate"]

@export_group("Screen scale")
## How big one UI pixel draws, in OS points (one pixel on a normal screen, two on a Retina one), before the player's
## UI scale setting. Keeps the UI about the same physical size on any screen; it never draws bigger than filling a
## 1920x1080 screen would (`UiScale`).
@export_range(0.25, 1.5, 0.05) var points_per_px: float = 0.5

@export_group("Frame")
## Gap between modules, and between a band's edge and the bands beside it, in base units.
@export_range(1, 4, 1) var gap_units: int = 2
## Margin from a band's modules to the screen edge the band sits on, in base units.
@export_range(1, 12, 1) var edge_units: int = 6
## Least thickness of a framed band (the bottom bar, a sidebar), in base units.
@export_range(10, 60, 1) var band_units: int = 24

@export_group("Minimap")
## Side of the square minimap, in base units.
@export_range(16, 60, 1) var minimap_units: int = 27
## Radius of a unit's blip on the minimap, in pixels.
@export_range(2.0, 12.0, 0.5) var blip_radius: float = 4.0

@export_group("Selection panel")
## Width of the selection panel, in base units.
@export_range(30, 120, 1) var selection_width_units: int = 48
## Side of the square unit portrait when one unit is selected, in base units.
@export_range(12, 40, 1) var portrait_units: int = 16
## Width of one cargo slot in the selected carrier's hold view, in base units.
@export_range(2, 8, 1) var cargo_slot_units: int = 4
## Side of one card in the selection grid (a type, or a unit when one type is selected), in base units.
@export_range(8, 24, 1) var selection_card_units: int = 9
## Columns of the selection card grid.
@export_range(1, 8, 1) var selection_columns: int = 4
## Rows of the selection card grid; more cards than fit end in a "+N" card.
@export_range(1, 6, 1) var selection_rows: int = 3
## Side of the square ability button (F) under the selection, in base units.
@export_range(6, 16, 1) var ability_button_units: int = 9

@export_group("Command grid")
## Columns of the command and build grid.
@export_range(1, 8, 1) var command_columns: int = 4
## Rows of the command and build grid.
@export_range(1, 6, 1) var command_rows: int = 3
## Side of one grid cell, in base units.
@export_range(6, 20, 1) var command_cell_units: int = 8

@export_group("Strategy HUD")
## Width of the strategy HUD's right column (resource counter, production), in base units.
@export_range(30, 80, 1) var strategy_panel_units: int = 46
## Width of the strategy HUD's left column (commands), in base units.
@export_range(20, 80, 1) var command_panel_units: int = 34
## Most height the operations panel's lists (operations, steps, squads) take before they scroll, in base units each.
@export_range(8, 60, 1) var operation_list_units: int = 18
## Side of one commander ability slot, in base units.
@export_range(6, 20, 1) var ability_slot_units: int = 10

@export_group("Preparation")
## Width of each of the preparation screen's three columns, in base units.
@export_range(40, 110, 1) var prep_column_units: int = 70
## Height of the preparation screen's lists (they give way on a short screen), and the most the preparation map's
## squad list takes before it scrolls, in base units.
@export_range(20, 110, 1) var prep_list_units: int = 62
## Width of the unit count figure and its - and + buttons, in base units.
@export_range(5, 16, 1) var prep_step_units: int = 8

@export_group("Feedback")
## Seconds a HUD button's acid-green press flash takes to fade (linear), so even a quick click shows it landed. 0 is off.
@export_range(0.0, 0.6, 0.01) var press_flash_time: float = 0.16
## Opacity the press flash starts at.
@export_range(0.0, 1.0, 0.05) var press_flash_strength: float = 0.7

@export_group("HUD swap")
## Seconds one module takes to trace in or out when the RTS and strategy HUDs swap.
@export_range(0.05, 2.0, 0.05) var swap_time: float = 0.45
## Seconds between one module starting and the next.
@export_range(0.0, 0.5, 0.01) var swap_stagger: float = 0.06
## Seconds after the outgoing HUD starts before the incoming one does.
@export_range(0.0, 2.0, 0.05) var swap_delay: float = 0.3
## Size of a glitch block in pixels: along the trace, then across it.
@export var glitch_cell: Vector2 = Vector2(24.0, 8.0)
## Width of the flickering band behind the trace front, as a fraction of the module.
@export_range(0.0, 1.0, 0.05) var glitch_band: float = 0.3
## How far the block streaks lag each other, as a fraction of the module.
@export_range(0.0, 1.0, 0.05) var glitch_jitter: float = 0.35
## Width of the solid acid-green head at the trace front, in pixels.
@export_range(0.0, 24.0, 1.0) var glitch_head: float = 6.0
## Flickers per second in the band.
@export_range(5.0, 60.0, 1.0) var glitch_flicker_rate: float = 30.0

@export_group("Loading screen")
## Width of the loading card, in base units.
@export_range(50, 160, 1) var loading_width_units: int = 88
## Width of a stage's status tag, in base units.
@export_range(12, 40, 1) var loading_tag_units: int = 20
## Seconds the finished screen holds before it fades.
@export_range(0.0, 2.0, 0.05) var loading_hold: float = 0.25
## Seconds the screen takes to trace away into the game.
@export_range(0.1, 2.0, 0.05) var loading_fade_time: float = 0.6
## Size of a fade block in pixels: down the screen, then across it (the width of a column).
@export var loading_cell: Vector2 = Vector2(28.0, 16.0)
## Height of the flickering band above each column's head, as a fraction of the screen.
@export_range(0.0, 1.0, 0.05) var loading_band: float = 0.45
## How far the columns lag each other, as a fraction of the screen.
@export_range(0.0, 2.0, 0.05) var loading_jitter: float = 0.8
## Height of the solid acid-green head of each column, in pixels.
@export_range(0.0, 80.0, 1.0) var loading_head: float = 28.0
@export_group("Controls menu")
## Least width of an action's name column, in base units.
@export_range(30, 120, 1) var keybind_name_units: int = 66
## Width of one key cap, in base units.
@export_range(12, 40, 1) var keybind_slot_units: int = 23
## Width of a row's reset button, in base units.
@export_range(8, 30, 1) var keybind_reset_units: int = 13
## Width of the section list down the left, in base units.
@export_range(20, 60, 1) var keybind_rail_units: int = 32
## Height of the binding list, in base units; it shrinks and scrolls on a screen without the room.
@export_range(30, 140, 1) var keybind_list_units: int = 88

@export_group("Readouts")
## How often the force and clock readouts refresh, per second.
@export_range(1.0, 30.0, 1.0) var readout_rate: float = 4.0
