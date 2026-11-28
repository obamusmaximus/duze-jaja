class_name BattlefieldStats
extends Resource
## Tunable numbers for a battlefield level, one .tres each (`tuning/battlefield_isthmus.tres`): the map's size, where
## the airfields and hovering motherships sit, and where test units go.

## The settings tuned most: first in the tuning panel, highlighted.
const KEY: Array[StringName] = [&"map_extent", &"mothership_standoff", &"mothership_altitude"]

@export_group("Map")
## Size of the whole map in metres (x, z), centred on the origin. The sea, the seabed and the camera bounds follow it.
@export var map_extent: Vector2 = Vector2(3000.0, 2000.0)

@export_group("Loading")
## Builds the ground, shore and map grid side by side on worker threads while loading. Off: one after another, for
## comparing. Read at level load.
@export var threaded_load: bool = true

@export_group("Airfields")
## Where the middle of team 0's airfield stands (x, z), in metres: on flat high ground on its side. Read at level load.
@export var airfield_west := Vector2(-360.0, -5.0)
## Where the middle of team 1's airfield stands (x, z), in metres. Read at level load.
@export var airfield_east := Vector2(440.0, 5.0)

@export_group("Motherships")
## How far each mothership hovers from the middle of the map, along x, in metres. Its long side faces the land.
@export_range(200.0, 6000.0, 10.0) var mothership_standoff: float = 1100.0
## Height of the motherships' underside above the sea, in metres.
@export_range(10.0, 600.0, 5.0) var mothership_altitude: float = 140.0

@export_group("Test unit spots")
## Where team 0's test fighters and VTOLs start (x, z): keep it well clear of high ground, so taking one over at once
## is safe (over the sea off its island). Read at level load.
@export var flyers_west := Vector2(-780.0, -40.0)
## Where team 1's test fighters and VTOLs start (x, z). Read at level load.
@export var flyers_east := Vector2(900.0, -40.0)
## Where team 0's first starting carryall hovers (x, z), over its island; further ones line up along z. Read at level
## load.
@export var carryalls_west := Vector2(-300.0, -150.0)
## Where team 1's first starting carryall hovers (x, z). Read at level load.
@export var carryalls_east := Vector2(520.0, -90.0)
## Where team 0's first test Explorer starts (x, z): flat ground on its island; further ones line up along z.
@export var explorer_west := Vector2(-430.0, -130.0)
## Where team 1's first test Explorer starts (x, z).
@export var explorer_east := Vector2(560.0, -170.0)
## The test units stay within this many metres of their airfield (0: no limit). Where land links join the teams they
## also stay nearer their own airfield than the other's.
@export_range(0.0, 3000.0, 25.0) var spawn_radius: float = 0.0
## The test units are spread over their team's island (the one its airfield is on), on ground no steeper than this,
## in degrees.
@export_range(1.0, 35.0, 0.5) var spawn_max_slope_deg: float = 12.0

@export_group("Test flyer")
## Speed of the test flyer used for the travel-time readout, in metres per second.
@export_range(5.0, 300.0, 1.0) var flyer_speed: float = 50.0
