class_name CaptureStats
extends Resource
## Tunable numbers for capture points (`capture/`, `tuning/capture_default.tres`; `docs/mechanics/capture.md`).

## The settings tuned most: first in the tuning panel, highlighted.
const KEY: Array[StringName] = [&"capture_time", &"zone_diameter", &"extra_unit_speed", &"tower_range"]

@export_group("Capture")
## How far across (metres) the capture zone is, and the bubble where it meets flat ground.
@export_range(20.0, 500.0, 5.0) var zone_diameter: float = 150.0
## Seconds one unit alone takes to capture a point (speed 1).
@export_range(5.0, 600.0, 5.0) var capture_time: float = 60.0
## Capture speed each further unit of the same team in the zone adds (1 is one unit's speed).
@export_range(0.0, 2.0, 0.05) var extra_unit_speed: float = 0.25
## The speed an unfinished capture drains at with nobody in the zone (0: it stays).
@export_range(0.0, 5.0, 0.05) var decay_speed: float = 1.0

@export_group("Bubble look")
## Height (metres) of the bubble's centre above the ground. Above 0 it is more than a half dome.
@export_range(0.0, 100.0, 0.5) var bubble_lift: float = 15.0
## Opacity of the bubble's skin (its rim glows brighter).
@export_range(0.0, 1.0, 0.01) var bubble_opacity: float = 0.08
## Seconds the bubble takes to unfurl from its top when it appears.
@export_range(0.1, 20.0, 0.1) var unfurl_time: float = 3.0

@export_group("Bubble detection")
## How easily a bubble is detected, as a unit's signature is: it multiplies each observer's sensor range, and no
## longest detection range holds it back. This large, only the line of sight to its top matters.
@export_range(1.0, 2000.0, 1.0) var bubble_signature: float = 1000.0
## Observers (units and sensors) of one team that try to see one undiscovered bubble each tick, in turn. Higher finds
## it sooner and costs more.
@export_range(1, 100, 1) var sight_checks: int = 2

@export_group("Radar tower")
## How far (metres) a point's radar tower detects a vehicle or aircraft of signature 1, with a clear line over the
## terrain; a bigger signature is seen further. It never sees infantry.
@export_range(50.0, 3000.0, 10.0) var tower_range: float = 600.0
## The longest range (metres) a tower detects anything at, in place of the usual `max_detect_range`.
@export_range(100.0, 5000.0, 10.0) var tower_max_range: float = 1400.0
## Height (metres) above the point's ground that the tower looks from. Higher sees over more ridges.
@export_range(2.0, 100.0, 0.5) var tower_height: float = 24.0
## A tower looks at a unit it isn't already seeing only once every this many of that unit's vision checks (its
## sweep). Higher is cheaper and slower to pick up.
@export_range(1, 20, 1) var tower_sweep_checks: int = 3
## Metres between the terrain samples along a tower's sight line. Coarser is cheaper and can see past thin ridges.
@export_range(2.0, 32.0, 0.5) var tower_sight_step: float = 8.0
## The tower's model (a prototype in `capture/models/`, or an imported one), standing at the point's middle.
@export var tower_model: PackedScene = preload("res://capture/models/radar_tower_proto.tscn")


func zone_radius() -> float:
	return zone_diameter * 0.5


## The radius of the bubble's sphere, whose centre is `bubble_lift` above the ground.
func bubble_radius() -> float:
	return Vector2(zone_radius(), bubble_lift).length()
