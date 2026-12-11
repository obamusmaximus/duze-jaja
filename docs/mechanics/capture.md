# Capture points

The points the island battle is fought over. Design: `GAME_DESIGN.md` ("Capture points"). Tunables: `CaptureStats` (`tuning/capture_default.tres`, Map tab); the carryall's rush is `CarryallStats.capture_run_boost`.

**Scripts:** `capture/capture_point.gd` (one point as data), `capture_points.gd` (simulation), `radar_tower.gd` (`RadarTower`, the point's sensor), `capture_view.gd` (view), `models/radar_tower_proto.gd`, `tuning/capture_stats.gd`; plugs into `levels/level_plan.gd` (where they are), `levels/battlefield_level.gd` (`_build_capture_points`), `vision/vision.gd` (`sees_beacon`), `units/unit_registry.gd` (`shield_crossing`), `orders/command_issuer.gd` (`_capture_run`).

## How it works
- **Points** come from the level's `LevelPlan` (`IsthmusPlan`'s nine). `CapturePoints` (group `capture_points`) steps them on the fixed tick after units and vision.
- **Capturing:** living ground units within the zone (`zone_diameter`) count; flyers, hovering or landed, and units aboard a hold don't. One unit takes `capture_time`; each further one of its team adds `extra_unit_speed`. Both teams inside: nothing moves. Nobody inside: an unfinished capture drains at `decay_speed`. A team facing another's unfinished capture drains it first, then builds its own; the owner standing in its point drains an enemy's the same way. An enemy flips an owned point with one full capture (no neutral step), and the owner keeps it until then.
- **Bubble:** an owned point has one (the Explorer's shader, as wide as the zone, centre `bubble_lift` up).
- **Bubbles block fire:** every owned point's bubble, found or not, stops any shot whose line crosses its shell, both ways and for both teams. `CapturePoints.shot_crossing` is the one test (a sphere; a line with both ends inside crosses nothing), reached through `UnitRegistry.shield_crossing` / `is_shielded`. `Weapon.in_range` is false across a shell, so targeting skips such enemies and an attacker closes in until it is through (`OrderBrain._fight`). Shots stop at the shell with their hit effect (`combat.md`). Movement, detection and locking pass. The Explorer's bubble blocks nothing.
- **Finding it:** each enemy team's units and sensors take turns (`sight_checks` per bubble per tick) trying to see its top: range is sensor range × `bubble_signature` with no `max_detect_range` cap, and `LineOfSight` over the terrain. `found_by` then keeps the team until the point changes hands; a new owner's bubble has to be found afresh. Signals `captured`, `bubble_found`.
- **Radar tower** (`RadarTower`, a `VisionSensor`; `CapturePoint.tower`, added to `Vision` with the point): a sensor of the point's owner, switched when the point flips; a neutral point's tower sees for nobody. It detects any unit whose armor isn't infantry (aircraft and machinery) through the usual detection (`vision.md`), from `tower_height` above the point, at `tower_range` × signature (with the height bonus), capped at `tower_max_range` in place of `max_detect_range`. To stay cheap it looks at a unit it doesn't already see only every `tower_sweep_checks`th check, along a sight line sampled every `tower_sight_step`. It finds enemy bubbles like any sensor, but adds no watched ground (coverage assumes a target any sensor sees). A contact the tower held is lost by the old owner when it flips.
- **What a player sees (`CaptureView`):** a ring round the zone laid on the ground, the tower model (`tower_model`, livery in the colour of the owner as known) and name, in the colour of `owner_known_to(team)` (neutral if unknown, so a point lost unseen reads as neutral), the bubble whenever that is known, in every view, and the percentage only for the player's own capture or one against its point.
- **Carryall run:** a move order whose target is inside the zone of a point **the ordering team holds** (checked as the order is given) makes its carryalls fly `capture_run_boost` faster until they get there (`Order.rush`). Loaded ones get a delivery instead, so they land, unload and fly home by themselves; empty ones just move. Anything else in the order moves as usual. Queued waypoints count too; attack-move doesn't. A move onto any other point is a plain move: to drop a load there, use F or Set LZ.

## Settled
- A plain move onto a point the team doesn't hold never unloads.
- Headless (scratchpad harness, isthmus): a held tower detects a tank and a fighter past `max_detect_range`, not a trooper beside them; flipping the point hands the tower over and the old owner loses the tank; a neutral tower sees nothing.

## Measured
- Radar towers: the stress benchmark with every point held (all nine towers looking) spent no more on vision than with none held (2.2 against 3.0 ms per tick, on a machine busy with other runs, so within noise). A tower's held contact is rechecked with one sight line; misses are cheap range rejects or a coarse line every `tower_sweep_checks`th check. If it shows, raise `tower_sweep_checks` or `tower_sight_step`.

## Tried and passed on

## Known issues
- A held point being guarded is kept supplied, and holding every point wins a trial (`match.md`). Not built: base areas, defences, forward spawns, tickets; capture points on the minimap; any sound or notice when a point flips or is found.
- Only the bubble's top is looked at, so a team that sees just its lower flank round a hill hasn't found it.
- A carryall's delivery goes on if the point is lost on the way.
- Towers find enemies far off, so holding points sets off "enemies detected" alerts for machinery and aircraft nowhere near the player's units (`audio.md`).
- A tower can't be destroyed or switched off; it only changes hands with the point. The AI makes no use of towers beyond the contacts they give its team.
- The tower model has no collision: units walk through it. No sound or notice when a tower is lost or gained.
- Test units (the pause menu's Test units button) spawn within reach of the home points, so those can start capturing at once.
