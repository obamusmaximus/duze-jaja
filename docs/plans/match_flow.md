# Plan: match flow

Build order from the match-flow design discussion (`GAME_DESIGN.md`, `docs/brainstorm.md`). Open steps are one-line sketches and get written out with the user before they start. No tunable values here: name the parameter, put the number in `tuning/`.

## Steps
1. [x] Airfield preset (built; see the mechanic docs).
2. [x] Mothership pads (built; see the mechanic docs).
3. [x] Night lighting pass (built; see the mechanic docs).
4. [ ] Capture points and base areas. Capturing and the bubble are built (`docs/mechanics/capture.md`); base areas aren't.
5. [x] Vision v1 (built; see the mechanic docs).
6. [ ] Stances, and squads as shared engagement. Rename `trooper` to grunt.
7. [ ] Player squad leader: the ping wheel (middle mouse marker, drag to a task: rally, attack, escort, follow me), orders to the player's own squad through `CommandIssuer`.
8. [ ] A production structure preset (placed inside a base area).
9. [ ] Radar emplacements, scan, cloak. (A held point's radar tower is built: `capture.md`.)
10. [ ] The Explorer loading window. (Squadrons moved to `match_trial.md` steps 3 and 4.)
11. [ ] Operations: phases, strike teams, the join menu.
12. [x] A first special unit for players: the commando (built out of order; `commando.md`).