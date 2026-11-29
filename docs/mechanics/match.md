# Match

How a match starts, how a held point is kept supplied, and how it is won. Design: `GAME_DESIGN.md` ("Match start", "Capture points"). Build order: `docs/plans/match_trial.md` (steps 6 to 9). Tunables: `MatchStats` (`tuning/match_default.tres`, Units tab).

**Scripts:** `match/prep/` (`prep_plan.gd` the plan being composed, `prep_store.gd`, `preparation.gd` the phase, `plan_operation_book.gd`, `prep_squad_screen.gd`, `prep_squad_editor.gd`, `prep_bar_module.gd` and `prep_squads_module.gd` + `.tscn`), `ui/hud/layouts/prep.tres`; `match/` (`opening_plan.gd` data, `match_trial.gd` the opening, `guard_supply.gd`, `match_rules.gd` winning, `isthmus_openings.gd` the hand-written plans, `match_banner.gd` view), `menus/trial_button.gd`; plugs into `orders/order.gd` and `command_issuer.gd` (`OPENING`), `economy/production.gd` (`reinforce`), `match/trial_setup.gd` (`TrialSetup`), `levels/battlefield_level.gd` (`trial_plans`), `levels/isthmus/isthmus_level.gd`.

## Match trial
- **Normal play** drops into the level as before. The pause menu's START (or RESTART) MATCH TRIAL reloads the level as a trial (`MatchTrial.request`, taken once by the next load). It shows only on a level with opening plans: the isthmus. Every team but the player's is an AI commander (`ai.md`).
- A trial starts clean (no test units, even from the stats) and orders both teams' openings at once.

- A trial opens with **preparation**; the openings are ordered when it ends. With `prep_time` 0 there is none and both sides play their hand-written plans at once (for headless runs).

## Preparation
- **Timer:** `MatchTrial` counts `prep_time` on the fixed tick (it stops with the pause menu) and signals `preparation_over`. Nothing is on the map yet; the match clock and the winning rules start when preparation ends. The view is held in the strategy view (V locked).
- **`PrepPlan`** is the plan being composed, plain data: squads (`SquadRecord`s whose `roster` is the make-up) and operations. It refuses an addition that would break the budget, the carryall limit, `squadron_max` or the ground/air split. `to_opening()` leaves empty squads out and makes the `OpeningPlan`.
- **Phase one** (`PrepSquadScreen`): budget, carryalls, what is left for the bank and the time; presets, saved squads (add, delete) and NEW EMPTY SQUAD; the plan's squads; the picked squad's name, job, - and + per unit type, guard supply switch, SAVE FOR REUSE (same name replaces) and REMOVE. A refused button is off, with the reason as its tooltip.
- **Phase two:** the operations map and panel (`operations.md`) on the plan, in their own HUD layout: a squad list on the left (click to pick, in place of a unit selection, for quick operations and ADD SELECTED), the bar (BACK, time, spending, READY) on top, operations on the right. Planned squads are drawn at the mothership.
- **READY** (either phase) needs a playable plan. When **time runs out** the plan is played as it stands, dropping squads from the end until it is within the limits. In both cases, and on BACK, an operation still being edited is saved if it has a step.
- **Filled in** with the last opening played on this level, else the team's hand-written plan. The last plan and saved squads live in `user://preparation.cfg` (`PrepStore`); data that doesn't read back is dropped.
- The enemy is an AI commander (`ai.md`): it plays an opening of its pick, ordered at the same moment as the player's, then takes over.

## Opening
- **`OpeningPlan`** is plain data: groups (a `SquadSpec` each, and whether guard supply serves it) and tasks (an operation's name, steps and group indices). Sent as `Order.opening`, once per team, refused outside a trial.
- **Limits:** cost within `opening_budget` (paid in place of the starting bank; the rest stays in the bank) and carryalls within `opening_carryalls`. A squad may be any size: it is split over as many holds as it needs (biggest units first), sharing none with another squad. A squadron takes no carryall and keeps to `squadron_max`.
- **Built at once** at the mothership: carryalls loaded on its four carryall pads, aircraft parked on its helipads; the rest start in the air beside it (`beside_gap`, `beside_spacing`). Then the operations are saved and the runner takes over.
- **A big squad** lists every carryall it was built into (`SquadRecord.carrier_ids`). It stays aboard until all have put it down; losing one loses only what that one held.
- Afterwards production works as before. The opening's carryalls come back to the four pads; those that find none wait at the holding point, and production reuses the empty ones that sit on them.

## Guard supply
- While a squad's operation stands at a **guard** step on a point its team holds, the squad's losses are built again on the shortest production line, paid at the usual price, automatically. Squads only, not squadrons.
- **Losses** are `SquadRecord.roster` (full strength: what it was built or formed with) less its members on the map and everyone of it in any hold. A member moved into another squad with G leaves the roster.
- One run per squad at a time, at most one hold (and what the bank pays for), the next no sooner than `supply_interval` after the last was ordered. A wiped-out squad is gone: nothing more is sent for it, but a run already built keeps it alive until it lands.
- The finished carryall is sent to the guard spot (to the squad, if it has moved on), faster if the point is held. The replacements join the squad as they land, and the operation gives them its current step. They ride apart from the operation: it doesn't wait for them.
- It keeps coming while the point is attacked. A run not started yet is called off (full cancel refund) once the squad stops guarding. It is an ordinary job on a line: the HUD shows "SUPPLY SQD n" and can cancel it (it is ordered again after `supply_interval`).
- **Off:** pause the operation for the squad, or `supplied` false in the plan; `supply_enabled` for everyone. It works in normal play too.

## Winning
`MatchRules` (trials only): the first time one team owns every capture point, it is the winner. `MatchBanner` shows victory or defeat with the match time, NEW TRIAL and KEEP PLAYING. The simulation runs on.

## Hand-written plans
`IsthmusOpenings`, written for either side (points by role: home, near, middle and far point of each link, enemy home, lagoon): "TWO FRONTS" (north and south pushes, a two-squad southern one, lagoon, home, a fighter scout run, air cover; team 0's default), "NARROWS PUSH" (team 1's default), "SOUTHERN HAMMER", "FAST SPREAD". `plans()` gives each team's default (preparation, headless trials); the AI picks from `catalogue()`. All leave money in the bank. Every plan has flak in its home guard and in most ground squads, so a carryall run into a held point meets anti-air (`GAME_DESIGN.md`: getting through must feel earned).

## Measured
Headless on the isthmus (`--fixed-fps 60`): both openings built as planned; nine minutes of play with captures, operation steps and supply runs to both teams' guard squads, no winner yet; every supply order was within what the squad had lost. A two-carryall squad survives losing one; call-off, winning, the restart button and a plain reload pass. The openings have not been watched on screen. Preparation: a headless harness covered limits, the stored plan, quick operations on the plan, the match left untouched until READY and the timer running out; both screens were looked at in screenshots, not clicked through by mouse. Tick cost is not measured: the machine was busy.

## Settled

## Tried and passed on

## Known issues
- A trial's two openings are the first full fight on the isthmus; its cost needs measuring on an idle machine (`../plans/optimization.md`).
- Preparation: the map starts at the bird's-eye view's usual zoom, so the ends of the map need a zoom or pan; planned squads all tether to one spot; a squad can't be picked by clicking the map (use the list); camera pan keys still act while a name is typed. Feel and layout not yet judged by the user.
- Saved plans hold map spots, so one saved before a heightmap repaint or a plan change may have steps off the points.
- No per-squad supply switch in the HUD (the leaning has one).
- The winner banner can't be clicked from the cockpit (the mouse is captured); use the pause menu to restart.
- Supply counts losses by type, so a squad formed in the field is replaced as it was when formed.
