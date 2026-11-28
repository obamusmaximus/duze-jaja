# Backlog

Work that is wanted but not scheduled into a build plan. Move an item into a plan (`docs/plans/`) when it is taken up, and delete it here.

## Carryalls and the strategy HUD
- **Marker behaviour:** attack, guard, gather, scout and LZ markers are placed and drawn but change nothing in the game (waits for the AI commander).
- **Unit pick-up and exfil:** a carryall can land and deliver but not load units again. EXFIL NEAREST only flies the nearest idle carryall to the selection and hovers. Needs pick-up (on landing zones too), then exfil (`carryall.md`).
- **Para-drop, gunner mount points, carryall sound** (`carryall.md`).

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
