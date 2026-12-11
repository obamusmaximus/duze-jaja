# rts-one

A top-down 3D real-time strategy game in Godot 4, along the lines of Red Alert 3 and C&C3, in which the player can also take over single units in first person. GDScript only, no addons.

**Working on it?** Start at [`AGENTS.md`](AGENTS.md) (any agent or person), then [`CLAUDE.md`](CLAUDE.md) (the rules) and [`STATUS.md`](STATUS.md) (the state).

## Setup
1. Install Godot 4.7 (standard build, not .NET) and have it on the path as `godot`.
2. After a fresh clone, and after adding a `class_name` or an asset: `godot --headless --path . --import`. On a fresh clone the first import prints errors about `UiTokens` and the theme; they are harmless, and a second import is clean.
3. Build the map cache once (`levels/isthmus/baked/`, not in git): play the game, or run `godot --headless --path . --quit-after 6000` (under a minute).

## Run and check
| What | Command |
|---|---|
| Play | `godot --path .` |
| Open the editor | `godot --path . --editor` |
| Clean-run check (prints only the version line) | `godot --headless --path . --quit-after 600` |
| Stress test | top of `debug/benchmark/stress.gd` |
| Map report, after repainting the heightmap | `godot --headless --path . res://debug/map_report/map_report.tscn` |

**Leak errors from the clean-run check** (`ObjectDB instances were leaked`, `resources still in use`) can be false: with the map cache missing or out of date (fresh clone, repainted heightmap, a script in `MapCache.BUILDERS` edited) the run ends in the middle of the rebuild. Build the cache (Setup, step 3) and check again.

There is no automated test suite: logic is checked with short headless scripts ([`docs/testing.md`](docs/testing.md)), visible changes with screenshots, and feel by the user playing.

**In the game:** the level loads empty. From the pause menu (Esc), START MATCH TRIAL plays a match against the AI, TEST UNITS (DEBUG) adds units to try things with, TUNING (DEBUG) edits every number live. All keys are in the controls menu (`ui/keybinds/key_catalog.gd`).

## Folders
| Folder | Holds |
|---|---|
| `levels/` | The isthmus (main scene), its base classes, loading and the map cache |
| `units/`, `orders/`, `combat/`, `vision/`, `map/`, `operations/` | The simulation: units and squads, orders, fighting, detection, pathing grid, operations |
| `match/`, `ai/`, `capture/`, `economy/`, `bases/` | A match: openings, supply and winning, the AI commander, capture points, production and carryalls, motherships and airfields |
| `camera/`, `views/`, `selection/`, `picking/`, `player/` | What the player sees and controls: RTS camera, bird's-eye view, cockpit, selection, orders by mouse |
| `ui/`, `menus/` | Theme, HUD, key bindings; pause menu and settings |
| `terrain/`, `water/`, `lighting/`, `materials/`, `fx/`, `props/` | The world's look: heightmap, sea, light and lamps, materials, effects, model fitting |
| `audio/` | Sound playback and commander alerts |
| `tuning/` | Every tunable number: stats classes (`*_stats.gd`) and their values (`.tres`) |
| `debug/` | Dev-only tools; gameplay never depends on them |
| `assets/` | Third-party and generated art and sound, with licenses (`assets/README.md`) |
| `tools/` | Scripts run outside the game (sound synthesis) |

## Docs
| Doc | Read it when |
|---|---|
| [`docs/plans/roadmap.md`](docs/plans/roadmap.md) | Choosing what to build next. Points at the active plan; `backlog.md` beside it holds unscheduled work |
| [`docs/mechanics/`](docs/mechanics/README.md) | Touching a mechanic. One doc each, listed in `STATUS.md`; its README has the rules for writing docs |
| [`docs/testing.md`](docs/testing.md) | Writing a headless test or a screenshot script |
| [`docs/performance.md`](docs/performance.md) | Building anything that runs every tick, scales with units or map size, or draws a lot |
| [`docs/style_guide.md`](docs/style_guide.md) | Building anything visible |
| [`docs/terrain_painting.md`](docs/terrain_painting.md) | Painting the heightmap in Krita |
| [`docs/playtest_log.md`](docs/playtest_log.md) | Reading a playtest log, when the user asks |
| [`GAME_DESIGN.md`](GAME_DESIGN.md) | Looking up a design decision |
| [`docs/brainstorm.md`](docs/brainstorm.md) | Looking up what is still open or parked |
| [`docs/prior_art.md`](docs/prior_art.md) | Looking up how other games solved something |
