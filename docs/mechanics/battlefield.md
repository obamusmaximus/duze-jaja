# Battlefield levels

## Isthmus (the level in use)
`levels/isthmus/isthmus.tscn`, the main scene and the only level. `IsthmusLevel` extends the abstract `BattlefieldLevel`, giving only its loading title, plan, openings and first draft.

**Scripts:** `levels/level_plan.gd` (`LevelPlan`), `levels/isthmus/isthmus_level.gd`, `isthmus_plan.gd` (`IsthmusPlan`), `isthmus_blockout.gd` (`IsthmusBlockout`), `debug/map_report/`.

**Its own tunables:** `tuning/battlefield_isthmus.tres` (size, standoff, airfields, start spots, `spawn_radius`), `heightmap_isthmus.tres` (a higher `soil_height`, or the plateaus turn into bare-summit blotches), `map_isthmus.tres`. Camera (`camera_rts.tres`) and sea (`water_default.tres`) are shared presets.

- **Shape:** two team islands joined into a ring round a lagoon by a narrow north link (the choke) and a wide south link. Not mirrored, but matched: a home plateau at the same height each, massifs between home and lagoon, spurs that split the south into two lanes, islets and sea stacks on the flanks, a lagoon islet only flyers reach.
- **Plan:** `IsthmusPlan` holds nine capture points, their links and named places. Capture points and the Krita layers read it; the blockout also levels the ground under each point. After repainting, move points there (the points follow; regenerate the layers with 0).
- **Sample:** `heightmap.png` is the draft (written only when missing); `painting/sample_heightmap.png` is a spare copy that is never loaded, `painting/sample_preview.png` a picture of it with the plan.
- **Sizing** was by travel-time budgets at the unit speeds of the day: neighbouring points about 2 minutes apart on foot, motherships about 1.2 km off the coast.
- **Spawns:** with the teams joined by land, test units keep nearer their own airfield than the other's and within `spawn_radius`.
- **Grid and paths:** the grid's box reaches the flank islets, so it uses 3 m cells, and `MapStats.jump_point_search` is off (`pathing.md`).
- **Map report:** `godot --headless --path . res://debug/map_report/map_report.tscn` after repainting.

### Measured (headless M1, 2026-11-27, sample heightmap)
- Load about 0.5 s from the baked map, about 9 s when it is rebuilt (`heightmap.md`, "Measured"). Static memory about 545 MB; idle tick about 3.1 ms with the starting units. 1.94 M grid cells.
- Longest path call across the ring about 31 ms (jump-point search on, 3 m cells: raw searches up to 320 ms; 2 m cells: up to 1.1 s).
- Rendered, 1600 x 900: bird's-eye 60 fps (vsync); no stress test with a full fight on this level yet.
- Sample: all eight links walkable; narrowest walkable width 100 m north, 588 m south; per side 2.4 and 2.5 km2 of land, 61 and 64 % level, 33 and 35 ha level within 400 m of home; matching routes within 15 s of each other on foot.

## The shared level
**Scripts:** `levels/battlefield_level.gd` (`BattlefieldLevel`, extends `MatchLevel` in `levels/match_level.gd`), `levels/level_build.gd` (`LevelBuild`), `bases/base_layout.gd` (`BaseLayout`), `match/trial_setup.gd` (`TrialSetup`), `bases/mothership.gd`, `bases/models/mothership_proto.gd`; `debug/test_units/` (`TestUnitSpawner`, `TestUnitsButton`), `debug/battlefield/battlefield_readout.gd`. Tunables: the level's `BattlefieldStats` (World tab), `TestUnitStats` (Debug tab).

## How it works
- **Load:** spread over frames behind the loading screen (`ui.md`). A matching baked map is opened on the main thread (`heightmap.md`, "Baked map"; a threaded resource request took ten times longer, its meshes going through the rendering server from another thread). Otherwise `LevelBuild` decodes the PNG on a `WorkerThreadPool` task, then runs three side by side: ground (light bake, then chunk mesh arrays), shore field, map grid. Meanwhile the level's `process_mode` is disabled, so nothing ticks, processes or takes input; it is restored just before `MatchLevel._ready`, and the grid is published on the first physics tick after. `MatchLevel.loaded` (and `is_loaded`) marks the end: nothing may assume the level is whole after `add_child`. Leaving the tree mid-load waits for the tasks (`wait_all`). `BattlefieldStats.threaded_load` off runs the stages on the main thread, one at a time.
- **Threading hazards:** workers return plain data (engine objects are made on the main thread); `WorldMaterials.role()` isn't thread-safe; nothing may write heights or stats during the build; decode the heights (`prepare()`) before other tasks read them; only the heightmap path of `MapGrid.compute` can leave the main thread; don't wait on a group task from inside a pool task. Don't split the light bake or the meshes further: shadows carry across the map, and mesh tasks only reached 1.4x.
- **`BattlefieldLevel`** loads the heightmap (`heightmap.md`): `TerrainChunks`, `MapGrid.terrain`, `ShoreField` for the sea, and in terrain edit mode the authoring tools. Map area, camera bounds, sea size, motherships and camera far plane follow `BattlefieldStats` (a debounced `_apply_size`). The **map grid covers the dry land's bounding box** plus a margin (`_grid_area()`). Then the economy, `BaseLayout` (airfields, deck pads, base sensors), capture points and operations, and the views; with a trial asked for, `TrialSetup` (`match.md`). `MatchLevel`'s parts (`units`, `issuer`, `map`, `hud`, `camera_rig`...) are public for these helpers.
- **First draft:** the level's `_make_draft()` (`IsthmusBlockout`), written to the PNG only when it is missing (delete the PNG to regenerate). Then the PNG is the source of truth: paint over it in Krita.
- **Test units:** the level loads with none. The pause menu's TEST UNITS (DEBUG) button (once per load) calls `TestUnitSpawner.spawn` with `TestUnitStats`: `unit_count` ground units, half per team, spread over the land mass of their team's airfield on ground no steeper than `spawn_max_slope_deg` within `spawn_radius` (a fixed seed); fighters and VTOLs in a row at `flyers_west` / `flyers_east` (over open sea, safe to take over); carryalls, commandos and Explorers at their own spots. The level joins `test_unit_host` once loaded (debug builds). The spots are for the painted heightmap: repainting may need them moved.
- **Capture points** come from `make_plan()`; the mechanic is `capture.md`.
- **`Mothership`** (`bases/`, group `motherships`, `MothershipStats` in `tuning/mothership_default.tres`, World tab): hovers at `mothership_standoff` from the map centre along x (team 0 west, 1 east) at `mothership_altitude`, set by the level through `place()`. Hull length runs along z with the bow at -z for both, so the **long side faces the land** (starboard for the west ship, port for the east). The hull is the stats' `model` scene (`MothershipProto`, primitives at true scale, palette roles, team livery stripes) with named attachment points `CarryallPad0..n`, `HeliPad0..n` (its pads, `airfield.md`), `ProductionBay0..n`, `NavalDropBay`. Collision: two boxes on the Building layer; no grid footprint. A top-level radial-fade quad on the sea is the ground shadow.
- **`BattlefieldReadout`** (debug): fps, draw calls, map and grid size, grid build time, test-flyer travel time from each mothership. The camera starts over team 0's airfield.

## Measured
**Full-scale check** (`debug/benchmark/stress.gd`, 2026-11-27, on the since-removed atoll, 250 to 300 units): headless about 9.3 to 10.2 ms a tick; rendered at 1920 x 1080, about 16.5 ms a frame on the fight in the RTS view and 22 to 26 ms zoomed out and in the bird's-eye view, so those two miss 60 fps. Breakdown and fixes: `docs/plans/optimization.md`.

## Known issues
- Isthmus: the minimap's grid (sized for 200 m) is far worse on 7 km (`docs/plans/optimization.md` step 2); the bird's-eye view needs zooming out to take in the ring.
- Isthmus: a cross-map path search still takes up to about 30 ms in one tick.
- Mothership: no thruster glow, drone sound, bob or per-part health yet; shadow is a plain quad.
- Plants, rocks and detail are not added; the first draft is a blockout to repaint.
