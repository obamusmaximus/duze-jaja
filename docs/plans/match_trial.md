# Plan: match trial

A whole match against an AI commander, from a preparation phase to a win, to see how the match flows. Decisions: `GAME_DESIGN.md` ("Match start", "Capture points", "Squads", "Operations", "Flight"). Open questions: `docs/brainstorm.md` ("Match trial").

**One step per session.** The user chose larger steps here, so a step bundling several features is intended. If one really can't be finished, land what works, and note the rest under that step. No tunable values here, except starting values the user set that aren't in `tuning/` yet: move each there when built, then delete it here.

## Steps

1. [x] Rules of the battlefield (built; see the mechanic docs).

2. [x] Squads and squadrons (built; see the mechanic docs).

3. [x] Air: fast VTOL and the V (built; see the mechanic docs).

4. [x] Operations: simulation (built; see the mechanic docs).

5. [x] Operations: the map (built; see the mechanic docs).

6. [x] Match start, supply and winning (no preparation UI) (built; see the mechanic docs).

7. [x] Preparation screens (built; see the mechanic docs).

8. [x] AI commander (built; see the mechanic docs).

9. [ ] **AI against AI.** Both teams on AI, headless, writing a timeline of captures, losses and spending. Use it to fix what stalls or snowballs.

## After this plan
`optimization.md` (do its step 1 early if full AI fights stutter), then `match_flow.md` from step 4.
