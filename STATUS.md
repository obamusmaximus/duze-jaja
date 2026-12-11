# STATUS

Loaded into every Claude session through `CLAUDE.md` (other agents: open it yourself, `AGENTS.md`), so keep it short (about 600 words): an index, one line per mechanic. Detail lives in the mechanic's doc.

**Playtesting:** the user playtests thoroughly after every feature. If they don't mention a feature, it works as intended. Don't label things "not playtested".

_Last updated: 2026-12-11 (docs of the seven newest features checked against the code)_

## Mechanics (docs in `docs/mechanics/`)
| Mechanic | Doc | Where it stands |
|---|---|---|
| Battlefield level | `battlefield.md` | Isthmus only (`BattlefieldLevel` base); loads empty, test units from the pause menu. |
| Heightmap terrain | `heightmap.md` | Chunks, LOD, baked map (about 1 s level load), terrain edit mode. |
| Water | `water.md` | Faceted sea, shore field. |
| Camera (RTS view) | `camera.md` | Built. |
| Bird's-eye view | `birds_eye.md` | Built (V): post pass, clouds, blips, strategy picking. |
| Cockpit (first person) | `cockpit.md` | Built (J); helmet HUD; feel pass pending. |
| Flight model | `flight_model.md` | Jet and hover; feel passes pending. |
| Units, squads, squadrons | `units.md` | Built; flyers on the air layer, abilities (F); artillery (orbital strike on team-detected targets, rear rank, Overclock). |
| Orders | `orders.md` | Built; escort order (right-click an own unit), squadrons escort carried squads in operations and AI drops. |
| Pathing | `pathing.md` | Built; land regions; map changes. |
| Vision (scanner overlay) | `vision.md` | Detection, fog view, coverage, last known; feel pass pending. |
| Combat | `combat.md` | Built; damage by armor type; orbital strike (artillery). |
| RTS controls | `rts_controls.md` | Built. |
| Cargo | `cargo.md` | Built. |
| Economy and production | `economy.md` | Built. |
| Carryalls | `carryall.md` | Built; F deploys and stays (F packs up, H to pads), searchlights, long ground sensor; no para-drop or exfil yet. |
| Airfields and pads | `airfield.md` | Built. |
| Explorer | `explorer.md` | Built; base mechanics not built. |
| Commando | `commando.md` | Built; no fuel, F ability or jet sounds. |
| Capture points | `capture.md` | Built; radar towers (owner's sensor, sees machinery and aircraft far); no base areas or tickets. |
| Operations | `operations.md` | Built, with the strategy-map editor; direct orders detach a squad until done, then it rejoins; selected units show their operation. |
| Match trial | `match.md` | Preparation, openings, supply, winning. |
| AI commander | `ai.md` | Built; plays every non-player team in a trial; keeps a baseline of flak (production share, garrisons). |
| UI and HUD | `ui.md` | Tokens, theme, RTS and strategy HUDs; UI scale slider works across its range. |
| Audio and effects | `audio.md` | Built; commander alerts (detected, under attack, unit lost); Space jump not bound. |
| Lamps | `lamps.md` | Built. |
| Props (model fit) | `props.md` | `ModelFit` for unit models. |
| Debug tools | `debug_tools.md`, `../playtest_log.md` | Tuning panel (tabs by area, key settings, favourites, search), pause menu, playtest log, slow time. |

## Next up
**`docs/plans/match_trial.md` step 9** (AI against AI, headless timeline), then `optimization.md`. `docs/plans/roadmap.md` is the pointer; the backlog is `docs/plans/backlog.md` (its "Features built side by side" lists three known faults between the newest features: read it before touching operations, carryalls, escorts or artillery). The user is about to repaint `levels/isthmus/heightmap.png`.

## GDScript and engine gotchas
- Typed `@export var x: Camera3D` loads as null from a `.tscn`: verify node exports.
- A shader `vec3` uniform set from a `Vector3` is read as linear, even with `source_color`: pass `srgb_to_linear()` or a `Color`.
- A property of a `const` preloaded resource is read once at compile time (`const S := preload(...)`, then `S.x`): hold stats in a `var` (passing the const object on is fine).
- Reading another script's `static var` that holds a preloaded resource leaks at exit: keep it private and expose a `static func`. Check exits with `godot --headless --path . --quit-after 300` (only the version line).
- `Array[T]()` doesn't parse; a `const` can't hold `PackedVector3Array([...])`; scalars are copies; `(array[i] as PackedVector3Array).append()` appends to a copy.
- A subclass can't redeclare a parent's `const` (a stats subclass uses `KEY_MORE`, not `KEY`).
- Unit lists kept from the physics tick can hold freed units by `_process`: loop as `Variant` and check `is_instance_valid`.
- Anything keyed by map position must drop entries that go empty (aircraft cross the whole map).
- Anything repeated along a screen line must be clipped to the screen (`OperationGlyphs.on_screen_span`).
- A node moved in `_process` (camera rigs, per-frame multimeshes) needs `physics_interpolation_mode` off, or the debugger warns.
- An autowrapped `Label` needs a minimum width, or its minimum height is a word per line.
- Never create a node in a member initializer of a node that may be discarded before entering the tree: it leaks.

## Layout and branches
- Feature folders (`units/`, `orders/`, `map/`, `levels/`, `ui/`, ...); dev-only tools in `debug/`, one subfolder each. Each mechanic doc lists its scripts.
- Git: `origin` on GitHub. Feature branches off `main`, one topic each; merged and deleted when done.
