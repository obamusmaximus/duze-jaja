class_name LightStats
extends Resource
## Tunable numbers for a level's light and air (`WorldLight`): the sun, the ambient light, the haze that distance
## fades into, and the exposure. One .tres per preset (`light_day.tres`, `light_night.tres`); levels share presets
## instead of setting up their own light. Colours are palette roles (`UiTokens.WORLD_SKY`, `WORLD_HAZE`, `WORLD_SUN`,
## `WORLD_VOID`, and their `WORLD_NIGHT_*` versions picked by `night`), not tunables.

## The settings tuned most: first in the tuning panel, highlighted.
const KEY: Array[StringName] = [&"sun_elevation", &"sun_energy", &"ambient_energy", &"exposure", &"contrast",
	&"saturation"]

@export_group("Colours")
## On: the night palette roles (moon, blue sky, haze and ambient fill). Off: the day ones.
@export var night: bool = false

@export_group("Sun")
## Sun (at night, moon) height above the horizon (degrees). Lower gives longer shadows, which help big things read as big.
@export_range(5.0, 90.0, 1.0) var sun_elevation: float = 38.0
## Compass direction the sunlight comes from (degrees).
@export_range(-180.0, 180.0, 1.0) var sun_direction: float = -125.0
## Strength of the sunlight.
@export_range(0.0, 3.0, 0.05) var sun_energy: float = 1.0
## Softening of shadow edges (0 is hard, as the style guide wants).
@export_range(0.0, 2.0, 0.05) var shadow_blur: float = 0.4

@export_group("Terrain shadow")
## How much of the sunlight or moonlight the terrain's shadow blocks, on the ground and the sea (0 off, 1 all of it).
## Ambient light and lamps are never blocked.
@export_range(0.0, 1.0, 0.05) var terrain_shadow: float = 0.35
## How much the sea's own glow darkens in the terrain's shadow. Most of the sea's colour is that glow, so this is
## what makes a shadow show on water.
@export_range(0.0, 1.0, 0.05) var terrain_shadow_sea: float = 0.1

@export_group("Sky")
## On: a sky from the sky colour overhead to the haze colour at the horizon. Off: the black void (space, test maps).
@export var sky: bool = true
## Strength of the ambient light (haze-coloured), which fills the shadows.
@export_range(0.0, 2.0, 0.05) var ambient_energy: float = 0.5

## Share of the night sky's cells that hold a star (night skies only).
@export_range(0.0, 1.0, 0.01) var star_density: float = 0.0
## Brightness of the brightest stars; most are much fainter (0 is no stars).
@export_range(0.0, 3.0, 0.05) var star_brightness: float = 0.0
## Radius of the brightest stars on screen (pixels); fainter ones are smaller.
@export_range(0.5, 4.0, 0.1) var star_size: float = 1.4

@export_group("Sea and clouds")
## Strength of the sea's own glow, which most of its colour comes from. Day is 1.
@export_range(0.0, 2.0, 0.05) var sea_glow: float = 1.0
## Strength of the shore foam's glow (times `WaterStats.foam_glow`). Day is 1.
@export_range(0.0, 2.0, 0.05) var foam_glow_scale: float = 1.0
## Strength of the sun's or moon's glitter path on the sea (times `WaterStats.glitter_strength`). Lamps' glitter is
## not scaled. Day is 1.
@export_range(0.0, 2.0, 0.05) var glitter_scale: float = 1.0
## Strength of the bird's-eye view's cloud shadows (times `BirdsEyeStats.shadow_strength`). Low at night, so they
## aren't taken for the moon's shadows. Day is 1.
@export_range(0.0, 2.0, 0.05) var cloud_shadow_scale: float = 1.0

@export_group("Lamps")
## Brightness of every lamp (`LampSet`). Dimmer by day.
@export_range(0.0, 3.0, 0.05) var lamp_brightness: float = 0.35
## Brightness of the pools of light under pads and bases (0 by day).
@export_range(0.0, 3.0, 0.05) var pool_brightness: float = 0.0

@export_group("Haze")
## How fast distance fades into the haze (exponential fog density per metre; 0 is off). Haze is the main cue that
## something far away is far away, so big things read as big.
@export_range(0.0, 0.01, 0.0001) var haze_density: float = 0.0006
## How much the haze also covers the sky (0 leaves the sky clear, 1 fades it fully).
@export_range(0.0, 1.0, 0.05) var haze_sky_affect: float = 0.0

@export_group("Exposure")
## Overall brightness before tonemapping. Lower it if light hulls blow out to white.
@export_range(0.2, 3.0, 0.05) var exposure: float = 0.75
## The brightness that maps to pure white (filmic tonemap). Higher keeps more detail in bright surfaces.
@export_range(1.0, 16.0, 0.5) var white: float = 4.0

@export_group("Grade")
## Contrast of the RTS and first-person views, set to match the depth of colour in the bird's-eye view, which has
## its own grade (`BirdsEyeStats`). Higher deepens the darks. 1 is ungraded.
@export_range(0.5, 2.0, 0.01) var contrast: float = 1.25
## Colour saturation of the same two views. 1 is ungraded.
@export_range(0.0, 2.0, 0.01) var saturation: float = 1.35
