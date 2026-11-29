class_name OperationMapStats
extends Resource
## Tunable numbers for the operations map in the strategy view (`views/operations/`,
## `docs/mechanics/operations.md`, "The map"): capture point marks, routes, and the planner's clicks and drags.
## One `.tres` (`operation_map_default.tres`).

## The settings tuned most: first in the tuning panel, highlighted.
const KEY: Array[StringName] = [&"point_radius_px", &"line_width", &"march_speed"]

@export_group("Capture points")
## Radius of a capture point's hexagon, pixels.
@export_range(6.0, 60.0, 1.0) var point_radius_px: float = 15.0
## A click this near (pixels) to a point's centre is on the point; a step put down or dragged this near snaps to it.
@export_range(4.0, 80.0, 1.0) var point_snap_px: float = 30.0

@export_group("Routes")
## Radius of a step's node, pixels.
@export_range(4.0, 40.0, 1.0) var node_radius_px: float = 13.0
## Line width of a route's legs, pixels.
@export_range(1.0, 8.0, 0.5) var line_width: float = 3.0
## Length of one chevron of a leg still to go, and the gap between chevrons, pixels.
@export_range(4.0, 60.0, 1.0) var chevron_px: float = 11.0
@export_range(4.0, 80.0, 1.0) var chevron_gap_px: float = 16.0
## How fast the chevrons march toward the next step, pixels a second.
@export_range(0.0, 200.0, 1.0) var march_speed: float = 34.0
## Opacity of the operations that are neither picked nor being edited.
@export_range(0.05, 1.0, 0.05) var ghost_alpha: float = 0.4
## Turns a second of the brackets round an operation's current step.
@export_range(0.0, 2.0, 0.05) var current_spin: float = 0.25
## Blinks a second of the "awaiting go" tag.
@export_range(0.1, 4.0, 0.1) var blink_hz: float = 1.2
## A leg shorter than this on screen (pixels) shows no length or insert handle.
@export_range(20.0, 400.0, 5.0) var leg_label_min_px: float = 90.0

@export_group("Selected unit")
## Opacity in the bird's-eye view of the operation a selected unit is on (between the faint others and the picked one).
@export_range(0.05, 1.0, 0.05) var selected_alpha: float = 0.7
## Opacity of a selected unit's operation drawn in the RTS view.
@export_range(0.05, 1.0, 0.05) var rts_line_alpha: float = 0.45
## Half the size of the corner brackets round a selected unit's squadmates in the RTS view, pixels.
@export_range(4.0, 40.0, 1.0) var squadmate_bracket_px: float = 11.0
## How often the RTS view re-reads which operations and squadmates the selection has, times a second.
@export_range(1.0, 30.0, 1.0) var selected_refresh_hz: float = 8.0

@export_group("Editing")
## Radius of the insert handle in a leg's middle, and how near a click must be to use it, pixels.
@export_range(4.0, 30.0, 1.0) var insert_radius_px: float = 9.0
## A press on a step that moves farther than this (pixels) is a drag that moves the step.
@export_range(1.0, 30.0, 1.0) var drag_slop_px: float = 5.0
