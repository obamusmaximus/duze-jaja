class_name CarryallStats
extends Resource
## Tunable numbers for a carryall's behaviour (`units/carryall.gd`, `tuning/carryall_default.tres`): landing to
## deliver and the side gunners (its pads are `MothershipStats`). A unit type points at one from `UnitStats.carryall`;
## its hold is `UnitStats.cargo`, its flight (cruise height, climb rate) the usual `UnitStats` flight group.

## The settings tuned most: first in the tuning panel, highlighted.
const KEY: Array[StringName] = [&"unload_interval", &"liftoff_delay", &"side_gunners"]

@export_group("Delivery")
## Height (metres) of the carryall's body above the ground while it sits landed to unload.
@export_range(0.0, 10.0, 0.1) var landed_clearance: float = 1.0
## How close (metres) to the landing point the carryall gets before it starts to descend.
@export_range(0.5, 30.0, 0.5) var land_arrive_radius: float = 4.0
## Seconds between one unit leaving the hold and the next.
@export_range(0.1, 5.0, 0.1) var unload_interval: float = 0.7
## Gap (metres) between the carryall's body and the units standing round it.
@export_range(0.0, 10.0, 0.1) var unload_gap: float = 1.5
## Seconds the carryall waits on the ground after the last unit left, before it lifts off.
@export_range(0.0, 10.0, 0.1) var liftoff_delay: float = 1.0

## The deploy ability works with walkable ground at most this far (metres, flat) from the carryall.
@export_range(2.0, 100.0, 1.0) var deploy_reach: float = 20.0

@export_group("Boarding")
## How close (metres, edge to edge) a unit gets to a landed carryall before it steps aboard.
@export_range(0.0, 10.0, 0.1) var board_reach: float = 3.0
## Seconds between one unit stepping aboard and the next.
@export_range(0.0, 3.0, 0.05) var board_interval: float = 0.25

@export_group("Capture run")
## Speed multiplier for a carryall ordered onto a capture point, until it gets there.
@export_range(1.0, 3.0, 0.05) var capture_run_boost: float = 1.4

@export_group("Side gunners")
## How many infantry in the hold fire their own weapons at ground enemies from the carryall's sides. A carryall with
## no infantry aboard has no guns. They never fire at flyers.
@export_range(0, 8, 1) var side_gunners: int = 2
