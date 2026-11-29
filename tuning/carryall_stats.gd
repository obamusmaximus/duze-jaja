class_name CarryallStats
extends Resource
## Tunable numbers for a carryall's behaviour (`units/carryall.gd`, `tuning/carryall_default.tres`): landing to
## deliver and deploy, its sensors, its searchlights and the side gunners (its pads are `MothershipStats`). A unit type points at one from `UnitStats.carryall`;
## its hold is `UnitStats.cargo`, its flight (cruise height, climb rate) the usual `UnitStats` flight group.

## The settings tuned most: first in the tuning panel, highlighted.
const KEY: Array[StringName] = [&"unload_interval", &"liftoff_delay", &"ground_sensor_range", &"air_sensor_range",
	&"deployed_air_sensor_range", &"side_gunners"]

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

@export_group("Sensors")
## Sensor range (metres, against signature 1) for ground units and ground. Replaces the unit type's `sensor_range`
## for a carryall: it is a scout as well as a transport.
@export_range(0.0, 1000.0, 5.0) var ground_sensor_range: float = 160.0
## Sensor range (metres, against signature 1) for flyers while it is in the air.
@export_range(0.0, 1000.0, 5.0) var air_sensor_range: float = 60.0
## Sensor range (metres, against signature 1) for flyers while it is deployed (set down by F and staying).
@export_range(0.0, 1000.0, 5.0) var deployed_air_sensor_range: float = 400.0

@export_group("Searchlights")
## How many searchlights hang under the hull (0 turns them off).
@export_range(0, 4, 1) var searchlight_count: int = 2
## How far (metres) from the point straight below a searchlight's spot wanders.
@export_range(0.0, 200.0, 1.0) var searchlight_reach: float = 25.0
## How fast the spots wander (sweeps per second, roughly).
@export_range(0.01, 2.0, 0.01) var searchlight_sweep: float = 0.15
## Half angle (degrees) of a searchlight's cone.
@export_range(1.0, 45.0, 0.5) var searchlight_angle_deg: float = 8.0
## Brightness of a searchlight.
@export_range(0.0, 64.0, 0.1) var searchlight_energy: float = 4.0
## How far (metres) a searchlight reaches.
@export_range(10.0, 600.0, 5.0) var searchlight_range: float = 120.0
## Opacity of the faint cone of light in the air.
@export_range(0.0, 1.0, 0.01) var searchlight_beam_opacity: float = 0.12
## Seconds for the searchlights to go out (set down) or come on (in the air again).
@export_range(0.1, 10.0, 0.1) var searchlight_fade_time: float = 1.0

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
