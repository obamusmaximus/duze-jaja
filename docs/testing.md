# Headless testing

Read before writing a headless or `--script` test harness. Add a line here when a harness trips on something new.

- **Keep output short:** a harness prints one pass/fail summary (and the numbers it measured), not per-tick logs. Pipe runs through `tail` and the engine's noise through `grep -v`, so a run's output stays a few lines.

- A level load opens the baked map (`heightmap.md`, "Baked map") if it matches. To time or test the build itself, delete the level's `baked/` folder first. To edit a heightmap in a test, point `HeightmapStats.source_path` at a copy under `user://`, never at the painted PNG.
- New `class_name`s need `godot --headless --import` before headless runs can see them.
- A `--script` harness (`extends SceneTree`) can't name autoloads as globals at compile time: reach them with `root.get_node("PlaytestLog")`.
- Headless runs have no renderer, so `PlaytestLog`'s screenshot logs a harmless "Parameter t is null" error.
- Code that uses `get_tree().current_scene` gets null when a script adds the level to `root`.
- Autoloads (`Sfx`) are not yet registered while a `--script` harness runs `_init`: `await process_frame` before loading a level whose scripts name them. Leave vars untyped rather than typing them as such a script's class (`CockpitView`, `CameraRig`): the type compiles it with the harness.
- Run one level load per process when comparing several loads.
- To change a stats resource before loading a level, keep the loaded resource in a variable: otherwise it can be freed and the level loads a fresh copy.
- A GDScript lambda captures locals by value: assigning to an outer variable inside one (a signal callback collecting results) changes nothing outside. Mutate a container instead (`got[0] = x`).
- For a deterministic run (comparing a trace before and after a refactor), pass `--fixed-fps 60`; without it the physics step count follows wall time.
- A screenshot script on a small window must set `root.content_scale_mode = Window.CONTENT_SCALE_MODE_DISABLED`, or the project's 1920x1080 stretch shrinks everything to a corner.
- A windowed screenshot harness (no `--headless`, `--resolution WxH`, `--script`): add the level to `root`, `await` a second or so, then `root.get_viewport().get_texture().get_image().save_png(path)`. Add your own `Camera3D` and frame it with `look_at_from_position` once it is in the tree (`look_at` fails inside `_init`).
- A windowed screenshot harness can hang waiting on `RenderingServer.frame_post_draw` (the window stops drawing when covered) and return stale frames without it: call `RenderingServer.force_draw()` before reading the image.
- Keep harness scripts out of the project folder (or delete them after the run, with their `.uid`).
- Push input with `root.push_input(event, true)` (local coordinates) to use viewport points such as `unproject_position()`; without `true` the event is mapped from the tiny headless window and lands far off.
- Headless reports the mouse at (0, 0), a screen corner: turn off `CameraStats.edge_scroll_enabled` in the test or the camera pans away.
- Measure cost by wall time over many ticks (`Time.get_ticks_usec()` around a loop of `await physics_frame`); `Performance.TIME_PHYSICS_PROCESS` sampled from a harness gives misleading numbers headless.
- A battlefield level loads over many frames: after `add_child`, `if not level.is_loaded: await level.loaded` before touching it (its `_ready` returns at once).
- The level builds the map and registers units on its first physics tick: wait a few ticks after adding it. A unit that died is freed at the end of the frame: check `is_instance_valid()` before reading one you held.
- The full-scale stress test is `debug/benchmark/stress.gd` (arguments at its top, caveats in `docs/plans/optimization.md`, "Measuring"). A `--script` harness can be extended from a scratch script (`extends "res://debug/benchmark/stress.gd"`) for one-off A/B runs.
- With `--fixed-fps` headless, wall time per tick includes background threads' effect on the main thread, which per-system timers miss: check the wall time too.
- To frame your own camera in a loaded level: pause the tree, disable `CameraRig` (`process_mode`), then `make_current`, aim, `reset_physics_interpolation()` and wait a few frames, or the shot shows the rig's or a blended view.
- A script error in a `--script` harness leaves Godot running for good: log to a file, run it in the background and read the log.
- Editing any script listed in `MapCache.BUILDERS` (even a timing print) makes the next load rebuild the map (about 10 s) and re-save it: time loads only on the second run after such an edit.
- A windowed screenshot right after `loaded` catches the loading screen's exit glitch: wait about 3 s first.
- **AI against AI** (`--headless --fixed-fps 60`; the first match minute took about 10 s on the M1, later ones take longer): after the first `await process_frame`, and before instancing the level, set `prep_time` to 0 on `load("res://tuning/match_default.tres")` (keep it in a variable), then `var trial: GDScript = load("res://match/match_trial.gd")`, `trial.ai_everywhere = true`, `trial.request()`. After `loaded`, read `level.captures.points` (`owner`, -1 nobody), `level.rules` (`seconds()`, `winner`), `level.economy.bank(team)` and `level.ai_commanders[team].journal`. The journal keeps only its last entries: connect to its `added` signal for a whole match.
- Test units: `load("res://debug/test_units/test_unit_spawner.gd").spawn(level, load("res://tuning/test_units_default.tres"))` after `loaded` (loaded, not named: see the autoload note above). Any test that stars a tuning row writes `user://tuning_favourites.cfg`: delete it after.
