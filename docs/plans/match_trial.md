# Plan: match trial

A whole match against an AI commander, from a preparation phase to a win, to see how the match flows. Decisions: `GAME_DESIGN.md` ("Match start", "Capture points", "Squads", "Operations", "Flight"). Open questions: `docs/brainstorm.md` ("Match trial").

**One step per session.** The user chose larger steps here, so a step bundling several features is intended. If one really can't be finished, land what works, and note the rest under that step. No tunable values here, except starting values the user set that aren't in `tuning/` yet: move each there when built, then delete it here.

## Steps

1. [x] **Rules of the battlefield.** Clean start with a debug test-units button, carryall boost and self-unload only onto held points (a plain move elsewhere never unloads), bubbles block fire, and the Flak anti-air vehicle (`capture.md`, `units.md`).

2. [x] **Squads and squadrons.** Read: `economy.md`, `rts_controls.md`, `combat.md`, `vision.md` (awareness).
   - `squad_form` (proposed G) makes the selection a squad of any size. A unit is in at most one. Ground units make a squad, combat aircraft a squadron; a mixed selection makes both. Carryalls and Explorers are left out.
   - `squad_select` (proposed T): adds every other member of each selected unit's squad or squadron to the selection.
   - Both need `KeyCatalog` rows. Selection panel and strategy figures show membership.
   - Shared engagement: one member engages, the idle rest join. Control groups stay as they are.

3. [x] **Air: fast VTOL and the V.** Read: `units.md` ("Flyers"), `flight_model.md`, `airfield.md`, `orders.md`.
   - The VTOL's jet mode reaches its new top speed in first person and in the RTS autopilot. Move orders fly in jet mode, changing to hover to arrive, fight in place or land; short moves stay in hover.
   - A squadron travels in a V behind a leader, at a speed every member can fly; the next member leads if the leader dies. In a fight they take the same target, then re-form. Fighters and VTOLs mix.

4. [x] **Operations: simulation.** Read: `orders.md`, `pathing.md`, `capture.md`.
   - An operation is plain data: a name, ordered steps, the squads and squadrons assigned. Steps: deliver (landing spot), move, attack-move, scout (keep moving, don't stop to fight), capture a point, guard, wait for the commander's go, land (aircraft).
   - A runner on the fixed tick turns steps into orders. A squad moves at its slowest member's speed; an operation's squads wait for each other at each step.
   - A direct order to a squad pauses the operation for it until resumed.
   - A route helper fills capture steps along the lattice (`LevelPlan.links`). Changes only through `CommandIssuer`. Headless tests.

5. [x] **Operations: the map.** Read: `ui.md`, `birds_eye.md`, `rts_controls.md` (strategy view).
   - Strategy view: capture points on the map, click to add steps, drag or delete them, Save, assign squads. Quick assignment: pick a squad, click a point (makes deliver, capture, guard).
   - In a match: a list of operations to select, edit, pause, resume, give the go or end.
   - Built so the preparation phase can reuse it.

6. [x] **Match start, supply and winning (no preparation UI).** Read: `economy.md`, `carryall.md`, `airfield.md`, `capture.md`.
   - **Opening plan** as data: squads, squadrons and their operations. Paid from `opening_budget` (both teams) and checked against `opening_carryalls`. Each squad takes as many carryalls as it needs, shared with no other squad; squadrons take none.
   - Everything is built at once at the mothership; carryalls and aircraft that don't fit on pads start beside it. Then the operations run. Afterwards production uses the four carryall pads as now, and returning carryalls wait for one.
   - **Guard supply:** supply carryalls replace a guarding squad's losses on a held point (payment: `brainstorm.md`).
   - **Winning:** one team holds every point at once.
   - A pause menu button reloads the level into a trial. Headless test with two hand-written plans.

7. [x] **Preparation screens.** Read: `ui.md` and what step 5 built.
   - Phase one: compose squads and squadrons from unit types, with presets; budget and carryall count update live.
   - Phase two: step 5's map with these squads; Back returns to phase one.
   - The last plan is filled in and squads can be saved for reuse. A `prep_time` timer and a Ready button.

8. [x] **AI commander.** Planned in detail in `ai_commander.md`. Read: `orders.md`, `vision.md`, `economy.md`, `capture.md`.
   - A few hand-authored opening plans, one picked per trial.
   - A loop on only its team's contacts, found bubbles and own forces, acting through the same orders and operations as a player: hold (reinforce a threatened point), push (one target at a time: gather behind it, go when clearly stronger than the estimated defence), produce.
   - A debug panel with its goal, scores and reason; decisions go to the playtest log. **From here a trial can be played against it.**

9. [ ] **AI against AI.** Both teams on AI, headless, writing a timeline of captures, losses and spending. Use it to fix what stalls or snowballs.

## After this plan
`optimization.md` (do its step 1 early if full AI fights stutter), then `match_flow.md` from step 4.
