class_name AudioStats
extends Resource
## Tunable numbers for the audio system (audio/): bus volumes and how sounds fall off with distance from the camera's
## focus point. The cues themselves are `SfxCue` resources.

## The settings tuned most: first in the tuning panel, highlighted.
const KEY: Array[StringName] = [&"sfx_db", &"ui_db", &"ambient_db", &"music_db"]

@export_group("Bus volumes")
## SFX bus (combat, orders, selection), in decibels.
@export_range(-40.0, 6.0, 0.5) var sfx_db: float = 0.0
## UI bus (hover, click, confirm), in decibels.
@export_range(-40.0, 6.0, 0.5) var ui_db: float = -3.0
## Ambient bus (wind and the like), in decibels.
@export_range(-40.0, 6.0, 0.5) var ambient_db: float = -10.0
## Music bus, in decibels.
@export_range(-40.0, 6.0, 0.5) var music_db: float = -8.0

@export_group("Distance")
## Distance (metres from the camera's focus point) within which a world sound is at full volume.
@export_range(1.0, 200.0, 1.0) var full_volume_distance: float = 30.0
## Beyond this distance (metres) a world sound is not played at all.
@export_range(10.0, 500.0, 5.0) var max_distance: float = 140.0
## How strongly sounds pan left and right with the camera's view (0 = none).
@export_range(0.0, 1.0, 0.05) var panning: float = 0.6

@export_group("Voices")
## World sounds that can play at once across all cues.
@export_range(4, 64, 1) var world_voices: int = 32
## UI and flat sounds that can play at once.
@export_range(2, 32, 1) var flat_voices: int = 12

@export_group("Commander alerts")
## Seconds an enemy must have been out of contact before finding it again counts as new (and alerts again).
@export_range(0.0, 600.0, 5.0) var contact_fresh_after: float = 60.0
## Seconds after an "enemies detected" alert before another plays near it.
@export_range(0.0, 120.0, 1.0) var contact_cooldown: float = 20.0
## Seconds after an "under attack" alert before another plays near it.
@export_range(0.0, 120.0, 1.0) var attack_cooldown: float = 15.0
## Seconds after a "unit lost" alert before another plays near it.
@export_range(0.0, 120.0, 1.0) var lost_cooldown: float = 8.0
## Metres: an alert of the same kind within this distance of a cooling one is grouped with it (stays silent).
@export_range(0.0, 500.0, 5.0) var alert_group_radius: float = 60.0
## Seconds that must pass between any two alerts of one kind, wherever they are (a fight on two fronts).
@export_range(0.0, 30.0, 0.5) var alert_kind_gap: float = 4.0
## Seconds that must pass between any two alerts at all, so they never talk over each other.
@export_range(0.0, 10.0, 0.1) var alert_any_gap: float = 1.2
