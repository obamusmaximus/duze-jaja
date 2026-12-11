# Backlog

Work that is wanted but not scheduled into a build plan. Move an item into a plan (`docs/plans/`) when it is taken up, and delete it here.

## Carryalls and the strategy HUD
- **Marker behaviour:** attack, guard, gather, scout and LZ markers are placed and drawn but change nothing in the game (waits for the AI commander).
- **Exfil:** pick-up is built (F on an empty carryall, then right-click it). EXFIL NEAREST still only flies the nearest idle carryall to the selection, where it hovers. Needs one order that lands, loads and flies home, and boarding from the strategy view (`carryall.md`).
- **Para-drop, gunner mount points, carryall sound** (`carryall.md`).

## Features built side by side (2026-11-29)
Seven features were built at the same time in separate sessions, largely unsupervised, then merged. Each is described in its doc; what follows is where they meet, found by reading the merged code and by headless tests.

| Feature | Commit | Doc |
|---|---|---|
| Direct orders detach a squad, then it rejoins; selected units show their operation | `7d6938c` | `operations.md` |
| Carryall deploy, searchlights, split sensor range | `b4934af` | `carryall.md` |
| Radar towers | `9581da5` | `capture.md`, `vision.md` |
| Artillery, orbital strike, Overclock | `c2b5eb8` | `combat.md`, `units.md`, `orders.md` |
| Flak in presets and openings, AI flak baseline | `6ca808b` | `ai.md`, `match.md` |
| Escort order | `d38b59e` | `orders.md`, `operations.md` |
| Commander alerts | `63e6405` | `audio.md` |

**To fix** (each with its cause under "Known issues" in the doc):
- F can hardly deploy a carryall whose squad is on an operation, and a deployed one keeps its squad off the operation (`operations.md`).
- Squadrons keep escorting a carryall the player has taken off the operation, and hold up the step (`operations.md`).
- Several artillery waste their strikes on one target (`combat.md`).

**To decide with the user** (chosen by the sessions or left open):
- Should a radar tower's far contacts play "enemies detected" (`audio.md`)?
- Should the AI build artillery (`ai.md`)?
- Should artillery have a minimum range or a set-up time, and should its strike hurt friends (`combat.md`)?

## Open checks
- Double click on a single unit's card in the selection panel is untested.
- Bird's-eye sun tune (`birds_eye.md`).

## Candidates for later plans (from finished plans)
- **Air:** the aircraft roster and abilities (fighter prism ray linking two fighters into a strafing run, an artillery VTOL that lands and deploys), first-person weapons for aircraft, wingmen (an inhabited flyer leading an AI flight), throttle and more of the sim (energy, G-limits) if the feel pass asks.
- **Inhabiting** ground units and carryalls (their own controls); client-side prediction for the inhabited unit once networking starts.
- **Explorer:** base mechanics inside the bubble (placement, production, repair, supply), the bubble as a real shield, units walking in under it, carryalls docking with it.
- **AI:** influence grids if per-point pictures prove too coarse; raids, air missions, drops behind the line, Explorer use; the friendly delegate reading the player's guidelines; difficulty presets as `AiStats` variants.
- **Bigger systems:** networking (server-authoritative), guidelines (Leitlinien), buildings and placement, pause rules in multiplayer, the right-click order scheme option.
- **Debug:** the F4 map grid view takes about 1.5 s to draw the isthmus grid (a GDScript loop over 1.9 M cells); a native pass or a texture would make it instant.
