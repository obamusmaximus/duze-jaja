# Capture points

The points the island battle is fought over. Design: `GAME_DESIGN.md` ("Capture points"). Tunables: `CaptureStats` (`tuning/capture_default.tres`, Map tab); the carryall's rush is `CarryallStats.capture_run_boost`.

**Scripts:** `capture/capture_point.gd` (one point as data), `capture_points.gd` (simulation), `capture_view.gd` (view), `tuning/capture_stats.gd`; plugs into `levels/level_plan.gd` (where they are), `levels/battlefield_level.gd` (`_build_capture_points`), `vision/vision.gd` (`sees_beacon`), `units/unit_registry.gd` (`shield_crossing`), `orders/command_issuer.gd` (`_capture_run`).

## How it works
- **Points** come from the level's `LevelPlan` (`IsthmusPlan`'s nine). `CapturePoints` (group `capture_points`) steps them on the fixed tick after units and vision.
- **Capturing:** living ground units within the zone (`zone_diameter`) count; flyers, hovering or landed, and units aboard a hold don't. One unit takes `capture_time`; each further one of its team adds `extra_unit_speed`. Both teams inside: nothing moves. Nobody inside: an unfinished capture drains at `decay_speed`. A team facing another's unfinished capture drains it first, then builds its own; the owner standing in its point drains an enemy's the same way. An enemy flips an owned point with one full capture (no neutral step), and the owner keeps it until then.
- **Bubble:** an owned point has one (the Explorer's shader, as wide as the zone, centre `bubble_lift` up). - **Bubbles block fire:** every owned point's bubble, found or not, stops any shot whose line crosses its shell, both ways and for both teams. `CapturePoints.shot_crossing` is the one test (a sphere; a line with both ends inside crosses nothing), reached through `UnitRegistry.shield_crossing` / `is_shielded`. `Weapon.in_range` is false across a shell, so targeting skips such enemies and an attacker closes in until it is through (`OrderBrain._fight`). Shots stop at the shell with their hit effect (`combat.md`). Movement, detection and locking pass. The Explorer's bubble blocks nothing.
- **Finding it:** each enemy team's units and sensors take turns (`sight_checks` per bubble per tick) trying to see its top: range is sensor range × `bubble_signature` with no `max_detect_range` cap, and `LineOfSight` over the terrain. `found_by` then keeps the team until the point changes hands; a new owner's bubble has to be found afresh. Signals `captured`, `bubble_found`.
- **What a player sees (`CaptureView`):** a ring round the zone laid on the ground, a post and name, in the colour of `owner_known_to(team)` (neutral if unknown, so a point lost unseen reads as neutral), the bubble whenever that is known, in every view, and the percentage only for the player's own capture or one against its point.
- **Carryall run:** a move order whose target is inside the zone of a point **the ordering team holds** (checked as the order is given) makes its carryalls fly `capture_run_boost` faster until they get there (`Order.rush`). Loaded ones get a delivery instead, so they land, unload and fly home by themselves; empty ones just move. Anything else in the order moves as usual. Queued waypoints count too; attack-move doesn't. A move onto any other point is a plain move: to drop a load there, use F or Set LZ.

## Settled
- A plain move onto a point the team doesn't hold never unloads.

## Tried and passed on

## Known issues
- A held point being guarded is kept supplied, and holding every point wins a trial (`match.md`). Not built: base areas, defences, forward spawns, tickets; capture points on the minimap; any sound or notice when a point flips or is found.
- Only the bubble's top is looked at, so a team that sees just its lower flank round a hill hasn't found it.
- A carryall's delivery goes on if the point is lost on the way.
- Test units (the pause menu's Test units button) spawn within reach of the home points, so those can start capturing at once.
