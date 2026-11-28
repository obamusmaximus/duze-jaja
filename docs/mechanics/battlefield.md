# Battlefield levels

## Isthmus (the level in use)
`levels/isthmus/isthmus.tscn`, the main scene. `IsthmusLevel` extends `AtollLevel`, overriding only the loading title, the plan and the first draft, so everything under "How it works" applies to both.

**Scripts:** `levels/level_plan.gd` (`LevelPlan`), `levels/isthmus/isthmus_level.gd`, `isthmus_plan.gd` (`IsthmusPlan`), `isthmus_blockout.gd` (`IsthmusBlockout`), `debug/map_report/`.

**Its own tunables:** `tuning/battlefield_isthmus.tres` (size, standoff, airfields, start spots, `spawn_radius`), `heightmap_isthmus.tres` (a higher `soil_height`, or the plateaus turn into bare-summit blotches), `map_isthmus.tres`. Camera and water are shared with the atoll.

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

## Atoll (older, scale reference)

`levels/atoll/atoll.tscn`: a full-size sea with a sculpted heightmap atoll, a hovering mothership box per team and test units, built to measure what a battlefield costs and to pick the map size (`docs/plans/battlefield.md`, step 1). Tunables: `BattlefieldStats` (`tuning/battlefield_default.tres`, Map tab); the camera uses its own `tuning/camera_atoll.tres` (far zoom).

**Scripts:** `levels/atoll/atoll_level.gd` (extends `MatchLevel`, `levels/match_level.gd`), `level_build.gd` (`LevelBuild`), `atoll_blockout.gd`, `bases/mothership.gd`, `bases/models/mothership_proto.gd`; `debug/battlefield/battlefield_readout.gd`.

## How it works
- **Load:** spread over frames behind the loading screen (`ui.md`). A matching baked map is opened (`heightmap.md`, "Baked map"). Otherwise `LevelBuild` decodes the PNG on a `WorkerThreadPool` task, then runs three side by side: ground (light bake, then chunk mesh arrays), shore field, map grid; `AtollLevel._ready` awaits them. Meanwhile the level's `process_mode` is disabled, so nothing ticks, processes or takes input; it is restored just before `MatchLevel._ready`, and the grid is published on the first physics tick after. `MatchLevel.loaded` (and `is_loaded`) marks the end: nothing may assume the level is whole after `add_child`. Leaving the tree mid-load waits for the tasks (`wait_all`); quitting then prints Godot's leaked-object warnings. `BattlefieldStats.threaded_load` off runs the stages on the main thread, one at a time.
- **Threading hazards:** workers return plain data (engine objects are made on the main thread); `WorldMaterials.role()` isn't thread-safe; nothing may write heights or stats during the build; decode the heights (`prepare()`) before other tasks read them; only the heightmap path of `MapGrid.compute` can leave the main thread; don't wait on a group task from inside a pool task. Don't split the light bake or the meshes further: shadows carry across the map, and mesh tasks only reached 1.4x.
- **`AtollLevel`** loads the heightmap (`heightmap.md`): `TerrainChunks`, `MapGrid.terrain`, `ShoreField` for the sea, and in terrain edit mode the authoring tools (`heightmap.md`). The grid uses `tuning/map_atoll.tres` (2 m cells). Tunables for the terrain are `tuning/heightmap_atoll.tres` (`source_path` is `levels/atoll/heightmap.png`). Map area, camera bounds, sea size, motherships and camera far plane follow `BattlefieldStats` (a debounced `_apply_size`). The **map grid covers the dry land's bounding box** plus a margin (`_grid_area()`).
- **`AtollBlockout`** (`make(stats, heightmap)`): the first draft, written to the PNG only when it is missing (delete the PNG to regenerate). A reef ring with two passes (angles `PASS_ANGLES`) round a shallow lagoon, a big island (plain at its top height, a mountain north of centre, beaches), six small islands between the ring and the motherships, a seabed dropping to open sea. The Atoll group of `BattlefieldStats` shapes it; sizes are approximate. Then the PNG is the source of truth: paint over it in Krita.
- **Clean start:** the isthmus's test counts are zero (`battlefield_isthmus.tres`), so it loads with no units. The pause menu's TEST UNITS (DEBUG) button (`debug/test_units/`, once per load) calls `spawn_test_units` with the Test units counts of `battlefield_default.tres`, at the level's own spots. The level joins `test_unit_host` once loaded. The atoll's counts still apply at load.
- **Capture points** come from `_level_plan()` (the atoll's from `AtollBlockout.capture_points`); the mechanic is `capture.md`.
- **`Mothership`** (`bases/`, group `motherships`, `MothershipStats` in `tuning/mothership_default.tres`, Map tab): hovers at `mothership_standoff` from the atoll centre along x (team 0 west, 1 east) at `mothership_altitude`, set by the level through `place()`. Hull length runs along z with the bow at -z for both, so the **long side faces the atoll** (starboard for the west ship, port for the east). The hull is the stats' `model` scene (`MothershipProto`, primitives at true scale, palette roles, team livery stripes) with named attachment points `CarryallPad0..n`, `HeliPad0..n` (its pads, `airfield.md`), `ProductionBay0..n`, `NavalDropBay`. Collision: two boxes on the Building layer; no grid footprint. A top-level radial-fade quad on the sea is the ground shadow.
- **`BattlefieldReadout`** (debug): fps, draw calls, map and grid size, grid build time, test-flyer travel time from each mothership to the ring and the big island.
- Test units (`BattlefieldStats`): `unit_count` ground units, half per team, spread over the land mass of their team's airfield on ground no steeper than `spawn_max_slope_deg` (a fixed seed, so the same every load); `test_fighters` and `test_vtols` per team in a row at `flyers_west` / `flyers_east` (over open sea, safe to take over); the starting carryalls (`carryall.md`) and Explorers at their own spots. The camera starts over team 0's airfield. The spots are for the painted heightmap: repainting may need them moved.

## Measured (headless M1, 3500 x 2000 m, 4 m samples = 876 x 501)
Level load about 3.1 s (headless M1, PNG decode included); the 2 m grid (`tuning/map_atoll.tres`, about 0.9 M cells, the islets spread wide) has ten land regions. At 1 m cells (3.6 M) the grid took 7.4 s and the load 14 s. Paths on 2 m cells are coarser: judge them in play.

**Full-scale check** (`debug/benchmark/stress.gd`, 2026-11-27, 250 to 300 units): headless about 9.3 to 10.2 ms a tick; rendered at 1920 x 1080, about 16.5 ms a frame on the fight in the RTS view and 22 to 26 ms zoomed out and in the bird's-eye view, so those two miss 60 fps. Breakdown and fixes: `docs/plans/optimization.md`.

## Known issues
- Isthmus: test units are only a debug button away, so zero counts in its `.tres` are intended.
- Isthmus: the minimap's grid (sized for 200 m) is far worse on 7 km (`docs/plans/optimization.md` step 2); the bird's-eye view needs zooming out to take in the ring; the stress test and benchmarks still load the atoll.
- Isthmus: a cross-map path search still takes up to about 30 ms in one tick.
- Mothership: no thruster glow, drone sound, bob or per-part health yet; shadow is a plain quad.
- Plants, rocks and detail are not added; the first draft is a blockout to repaint.
- Editing the Atoll group of `BattlefieldStats` no longer reshapes the land (the PNG is the source); only a missing PNG regenerates.
