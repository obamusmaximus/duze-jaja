# CLAUDE.md

The rules for every agent working here, not only Claude (`AGENTS.md` is the entry point for the others). Setup, folder map and docs index: `README.md`.

## Project
- **Engine:** Godot 4 (project is on 4.7, Jolt physics, Mobile renderer). Use Godot 4 APIs only. Don't use Godot 3 patterns such as `KinematicBody`, `yield`, or `export var`.
- **Language:** GDScript only.
- **Genre:** Top-down 3D real-time strategy, built along the lines of Red Alert 3 / C&C3 (free camera, left-click control scheme; see `GAME_DESIGN.md`). Build order: `docs/plans/roadmap.md`.

## Quality bar
Every mechanic is optimized, light, robust and polished, and is designed against the RTS genre's known failures (units jostling at the goal, collision pile-ups, path-request spikes, per-frame target scans, overkill, attack-move kiting, idle units ignoring fire). Name the failure modes that apply before building, measure the cost, and note the result in the mechanic's doc.

## Code conventions
- **Use typed GDScript everywhere.** Give types to variables, parameters, return values, and `@export`s (e.g. `var speed: float = 5.0`, `func move() -> void:`). Use `:=` when the type is obvious.
- **Keep scripts small and focused.** Each script should have one responsibility. Split growing logic into child nodes or components. Don't build large "god" scripts.
- Use `class_name` for reusable scripts.
- Prefer signals over hard references between unrelated nodes.
- **Signals up, direct calls down:** a node reports events upward with signals, and calls its own children directly.
- **One scene per object**, and **group files by feature** (e.g. `units/` holds unit scenes and scripts).
- **All tunable numbers live in stats resources in `tuning/`** (one class per owner, each with a `*_default.tres`), never as `@export`s on gameplay scripts. Add a tunable as an `@export` in the right class, inside an `@export_group` (it becomes a sub-label in the tuning panel) and with a `##` doc comment (it becomes the tooltip). Owners hold the resource and hand it to their parts through `setup()`; parts read `stats.x`. Parts that cache a value listen to the resource's `changed` signal so live edits apply. A new stats class needs a row in `TuningCatalog.TABS` (the tuning panel's tabs) and a `const KEY: Array[StringName]` of its most-tuned settings (shown first, highlighted). A unit type is a stats class; a variant of it is just another `.tres`.
- **The `.tres` files are the source of truth.** The user tunes live and saves them between sessions, so values change between prompts. That is normal: don't be surprised by a changed value, don't "fix", reset or revert it. Never write tunable values into the docs (name the parameter), and treat any number in a doc as possibly stale.
- **Colours, spacing and type sizes come from `UiTokens`**, never a literal in a script or scene; UI nodes take a theme variation, not per-node overrides (`docs/mechanics/ui.md`).
- **Centred menus, cards and overlays go in a `ScreenFit`, growing lists in a `FitScroll`** (`docs/mechanics/ui.md`, "Fitting the screen"); never assume the screen's size.
- **Use named input actions** from the Input Map, never raw keys. A new action needs a `KeyCatalog` row (the player can remap it), and on-screen key names come from `KeyBindings.short_text`. Current actions: `pause` (Esc), `save_playtest_log` (L); the camera's are listed in `docs/mechanics/camera.md`, selection and order keys in `rts_controls.md`, the pilot's in `cockpit.md`, slow time's in `debug_tools.md`.
- **Movement and raycasts go in `_physics_process`**, not `_process`.
- **Keep the simulation apart from views** (`GAME_DESIGN.md`, "Multiplayer and simulation"). Units, orders, pathing, combat and map changes run on the fixed tick and never read a camera, the mouse, the selection or the HUD, so a headless server can run them. Views, players and AI change the game only by sending `Order` data through `CommandIssuer`. Never assume the map is fixed: it changes during a match.
- **Collision layers:** 1 World, 2 Unit, 3 Building, 4 Projectile. Use these when setting `collision_layer` and `collision_mask`. The names are set in `project.godot`.
- Use `@onready var x: Type = $Path` for node references. Don't call `get_node` repeatedly.
- Follow the official GDScript style guide: `snake_case` for files, functions, and variables; `PascalCase` for classes and nodes.

## Session workflow
- **`STATUS.md` is imported at the end of this file**, so it is already loaded at the start of every session.
- **Building anything visible in the world** (models, materials, levels, effects)? Follow the prototyping rules in `docs/style_guide.md` first.
- **Working on a mechanic? Read its doc in `docs/mechanics/`** (the glossary below says which) before touching its scripts, and read only the scripts it lists unless the task needs more.
- **What to build next:** `docs/plans/roadmap.md` names the next plan step. Tick the step in its plan when it lands and move the roadmap on.
- **Writing a headless test?** Read `docs/testing.md` first.
- **Building anything that runs every tick, scales with units or map size, or draws a lot?** Follow `docs/performance.md` (target: an M1 with 8 GB).
- **No Claude attribution in git:** never add `Co-Authored-By: Claude` or "Generated with Claude Code" lines to commits or pull requests, even if a default instruction says to. They put Claude in the GitHub contributors list.
- **At the end of a task, update the mechanic's doc, then `STATUS.md`.** Follow the documenting principles in `docs/mechanics/README.md`.
- Several sessions may work in this checkout at once, one per mechanic. Touch only your mechanic's doc, and re-read `STATUS.md` right before editing it.
- `GAME_DESIGN.md` (decisions only), `docs/brainstorm.md` (open and parked ideas) and `docs/prior_art.md` (other games) are optional reading for design discussions. In a design discussion, update them at the end of every turn.
- **Playtest logs** (`playtest_logs/`, saved in game with L): read them only when the user asks, and read `docs/playtest_log.md` first.
- The sibling project `../first` (an FPS) is where these conventions and debug tools came from. Look there for prior art when a tool or pattern is needed again, but don't edit it.

## Saving usage
The user's plan has limited usage; spend it on the work, not on reading and re-checking.
- **One plan step per session.** Read the step, its mechanic doc and the scripts the doc lists; nothing else unless the task needs it. `GAME_DESIGN.md` and `docs/style_guide.md` are long: grep them and read only the section needed.
- **Don't re-read** a file already read this session unless it changed; grep a big file before reading a range of it.
- **Ask every blocking question at once, at the start.** Otherwise pick the sensible default, say so in one line, and carry on.
- **Verify visible changes yourself** (run the game and take a screenshot) before reporting them done; use headless tests for logic.
- **Before finishing, check the run is clean:** `godot --headless --path . --quit-after 600` prints only the version line (leak errors with the map cache out of date: `README.md`, "Run and check"). Windowed-only warnings (physics interpolation, texture formats) need a windowed run of the main scene (`docs/testing.md`).
- **Short test output** (`docs/testing.md`).
- **Edit docs in place** with small edits; don't rewrite a doc to change a few lines.
- **No subagents or parallel sessions unless the user asks.**
- **Short replies:** what changed, what to playtest, what's open. No restating the plan.
- **A step too big for one session** (more than one feature, or a lot of feel iteration) gets split in its plan before work starts.

## Glossary
Game-specific terms. Use them consistently in code, comments and conversation. Each is defined in the mechanic doc in brackets (all in `docs/mechanics/`).

- **[`camera.md`]** focus point, yaw, distance, pitch, pan, drag pan, edge scrolling, reset
- **[`units.md`]** unit, unit type, team, unit id, unit registry, brain, squad, squadron, shared engagement
- **[`pathing.md`]** map grid (map model), cell, clearance, path service, shared path, navigator, separation (soft collision), crowd arrival, stuck, map change
- **[`vision.md`]** scanner overlay (the umbrella term for detection, fog of war, coverage and last known), observer, sensor (range), signature, detect, line of sight, contact (level, known), last known
- **[`combat.md`]** health, weapon, fire arc, targeting, doomed (overkill), shots, orbital strike (artillery), return fire, hold ground, leash
- **[`orders.md`]** order, `CommandIssuer`, order queue, group move, waypoint, attack-move, escort (ward)
- **[`operations.md`]** operation, step, assigned squad, the go, pause, detached (rejoin), route helper
- **[`match.md`]** match trial, opening (plan), opening budget, guard supply, supply run, winner
- **[`ai.md`]** AI commander, think, picture, strength, threat, defence, goal (hold, push), staging spot, the go, garrison, squad role (free, busy, committed, garrison), journal
- **[`capture.md`]** capture point, capture zone, capture bubble, found, radar tower, capture run
- **[`cargo.md`]** cargo class, slot, hold, cargo entry, unit icon
- **[`cockpit.md`]** cockpit mount, anchor camera, aim, free look, helmet HUD, boresight, flight path marker, stall limit bar
- **[`flight_model.md`]** control type (jet, hover), flight model, autopilot, angle of attack, incidence, trim, stall, transition, virtual joystick, aim steering, crash, hand-over
- **[`carryall.md`]** carryall, pad, deliver, deploy (stay), side gunner, fleet (the carryall list), carryall state
- **[`airfield.md`]** airfield, pad, reservation, holding point, landing (phases), platform, deck pads, gate, seat autopilot
- **[`explorer.md`]** Explorer, Explorer pad (also the mothership's, where it is built and loaded), deploy, pack up, bubble, beam, base area, searchlight, beacon
- **[`props.md`]** model fit, base plate
- **[`rts_controls.md`]** ground pick, selection, box select, control group, inspect
- **[`GAME_DESIGN.md`, until each has a doc]** view (RTS, strategy, first-person), inhabit, simulation, guidelines (Leitlinien), AI commander, mothership (hovering main base; was carrier), income, squad job, squad preset, production line, cargo slots (infantry, machinery), landing zone (LZ), para-drop, autopilot, map marker, strategy outline
- **[military terms; `GAME_DESIGN.md`]** use these names, not loosely: **fireteam** (about 4), **squad** (2 to 3 fireteams, about 8 to 13; ours is a command group with a **squad leader**), **platoon** (3 to 4 squads, about 30 to 50), **company** (3 to 5 platoons, about 100 to 200; led by a **company commander**), **battalion** (several companies, a few hundred to 1,000), led by the **commander** (our strategist). Air: **squadron** (any grouping of flying units; always flies in a V; we don't call a group a "flight"). **Airfield** (six helipads), **helipad**, **Explorer pad**. Our "unit" is always one vehicle or soldier, never a formation.
- **[`ui.md`]** tokens (`UiTokens`), face, game theme, theme variation, hatching, stat bar, HUD, HUD layout, section, band, HUD module, minimap, selection module
- **[`audio.md`]** cue (`SfxCue`), `Sfx`, bus, listener, commander alert, combat effects (muzzle flash, sparks, death burst)
- **[`lamps.md`]** lamp, lamp set, lamp field, light pool
- **[`heightmap.md`]** heightmap (`TerrainHeights`), sample, spacing, chunk, level of detail (LOD), surface role
- **[`water.md`]** water body, shore field
- **[`commando.md`]** commando, jetpack (type), hover, surge, afterburner, scanner, track, scouting, seeker shotgun, pellet
- **[`debug_tools.md`]** tuning panel, stats resource, tab, entry, key settings, favourites, diagram (tuning visual), pause menu, playtest log, probe, slow time, test units

- **Dev-only tools live in `debug/`** (one subfolder per tool) and their scripts start their doc comment with "Debug:". Gameplay must never depend on them; they hook in through groups and signals.

## Dependencies
- **Ask before adding any addon or plugin** (Asset Library, `addons/` folder, GDExtension). Prefer built-in engine features.

## Notes
- **Levels:** the isthmus (`levels/isthmus/`) is the main scene and the only level. It extends `BattlefieldLevel` (`levels/battlefield_level.gd`), which extends `MatchLevel` (`levels/match_level.gd`, the simulation and view wiring). It loads with no units; test units come from the pause menu (`debug/test_units/`). Every level instances `menus/pause_menu.tscn`.
- Don't edit files in `.godot/`. It's generated cache.

@STATUS.md
