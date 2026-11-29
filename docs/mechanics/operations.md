# Operations

The commander's planned actions: ordered steps that squads and squadrons carry out together. Design: `GAME_DESIGN.md` ("Operations"). Tunables: `OperationStats` (`tuning/operation_default.tres`, Units tab); the map's `OperationMapStats` (`tuning/operation_map_default.tres`, Controls tab).

**Scripts:** `operations/operation.gd`, `operation_step.gd` (data), `operations.gd` (the commands and the runner), `operation_route.gd` (route helper); `orders/order.gd`, `command_issuer.gd` (`_issue_operation`, `Order.pace`); `units/order_brain.gd` (pace); wired in `levels/battlefield_level.gd` (`_build_capture_points`, `level.operations`, `level_plan`).
**Map scripts (view):** `operations/operation_draft.gd` (editable data); `views/operations/operation_book.gd` (what panel and map plan with), `live_operation_book.gd` (the match's), `operation_planner.gd` (view state), `operation_map.gd` (clicks), `operation_overlay.gd` (drawing), `route_layout.gd` (steps on screen), `operation_glyphs.gd` (marks); `ui/hud/modules/operations_module.gd` (list), `ui/components/operation_editor_panel.gd` (editing page); `views/strategy/strategy_control.gd` (hands it the mouse first).

## How it works
- **Data:** an `Operation` has an id, team, name, `OperationStep`s (kind and spot), a current step and one `Slot` per assigned squad or squadron (paused, who has had this step's order). A squad is in at most one operation.
- **Commands** are orders through `CommandIssuer`: `Order.save_operation` (new with id 0, whose id is written back on the order; else replaces name, steps and squads), `end_operation`, `pause_operation`, `resume_operation` (squads, or all), `go_operation`. Refused without steps, for another team's operation, or (go) unless it stands at a wait or guard step. An edit keeps the progress unless the current step changed; an operation that had no squads starts from the top. `Operations` signals `changed` and `removed`; probe event `operation`.
- **Runner** (`Operations`, group `operations`, every `check_interval` on the fixed tick): gives each squad that isn't paused the current step as ordinary orders, marked `Order.from_operation`, all squads in one order so they form one block. The step moves on once **every running squad is done**; with all paused it waits. Past the last step the operation is done and stays until ended.

| Step | Orders | Done for a squad |
|---|---|---|
| deliver | its carryalls deliver to the spot | all of it is out; a squad already on the ground moves there instead |
| move, scout | move (no stopping to fight) | its members have finished the order |
| attack-move | attack-move | the same |
| capture | attack-move to the spot | the team owns the point there. With only aircraft in the operation (or no point there), on arrival |
| guard | attack-move; idle ground units beyond `guard_radius` are sent back | on the go |
| wait for go | none | on the go |
| land | land (aircraft; ground squads skip it) | all are down |

- **Squads in a hold:** whatever the step (but wait and land), their carryalls deliver them to its spot first, once none of them is still being built. The step's own order follows when they are all out. Guard supply's carryalls (`match.md`) are not waited for or flown by the runner.
- **Escorts:** while any of its ground squads ride carryalls to a step (not a wait or land step), the operation's squadrons escort those carryalls, spread over them in turn (`Order.escort`, `orders.md`), and aren't done with the step; once nothing is carried they get the step's own order.
- **Pace:** on an operation's move and attack-move (`Order.keep_pace`), each ground unit in a squad goes no faster than its squad's slowest on the map (`Order.pace`; not while fighting). Squadrons keep the V's own speeds (`units.md`).
- **Direct orders:** any move, attack, attack-move, stop, deliver, pick-up, land, board or escort that isn't the runner's pauses the operation for the squads it reaches, including a squad aboard an ordered carryall (a carryall's ability counts too). Inhabiting doesn't, nor do orders on the flown unit.
- **Pause, resume, end:** a commander's pause (and ending) stops the squad's units on the map; carryalls finish what they are doing. A paused squad doesn't hold the others back; resumed, it joins at the current step.
- **Resends:** a unit left idle short of the step (off a capture zone or guard spot, a carryall still loaded, an aircraft not down) gets the order again after `resend_delay`.
- **Player-flown units** aren't waited for, unless the whole squad is flown (or a player leads the squadron): then the player being at the spot counts as arrived.
- **Route helper** (`OperationRoute.captures`): capture steps along the shortest way over `LevelPlan.links`, from the point nearest the squad to the target, leaving out points the team holds. An unlinked point (the lagoon) gives only itself.

## The map (strategy view)
A view: it reads operations and squads and changes them only with the orders above, both through an **`OperationBook`**: the live one in a match, the preparation's plan before it (`match.md`; nothing runs there, so PAUSE and GO are hidden and END reads DEL). `OperationMap.use` swaps book and planner; the preparation HUD has its own of each.
- **Draft:** editing works on an `OperationDraft`, a plain copy (id 0 for a new one: name, steps, squads) that nothing in the match reads; SAVE sends it whole as one `save_operation`. The live operation runs on untouched while it is edited. The planner (`OperationPlanner`, shared by the panel and the map through `HudContext.planner`) holds the open draft, the picked operation and step, the armed step kind, the route helper switch and a hint. Nothing in them needs a running match.
- **Panel** (`OperationsModule`, strategy HUD, under the commands): a row per operation (name, squads, step, state: running, paused, guarding, awaiting go, complete, no squads); clicking picks it, which brightens its route. NEW (takes the selection's squads), EDIT, END (press twice), PAUSE or RESUME (all squads), GO (at a wait or guard step). Editing swaps in the editor page: name, an eight-kind palette (a kind with a spot arms the map click; wait for go and land go straight in after the picked step), ROUTE HELPER, the steps (pick, UP, DN, DEL), the team's squads (click to assign or drop; ADD SELECTED), SAVE, CANCEL. A draft whose operation ends closes.
- **Map clicks while editing** (`OperationMap`, before `StrategyControl`'s own): left on a step picks it, and a drag moves it (snapping to a capture point within `point_snap_px`; a capture step only moves between points); left on a leg's middle handle inserts the armed kind there; left on an own squad or loaded carryall assigns or drops it; left on the ground adds the armed kind after the picked step; right on a step deletes it. A capture step needs a capture point. With the route helper on, a capture also adds the points on the way (`OperationRoute`, from the step before or the squads, leaving out held points).
- **Quick operation:** not editing, with own squads selected (or a loaded carryall), a left click on a capture point saves deliver, capture and guard there, named "TAKE <point>". Hovering the point first previews it. Otherwise a click on a route picks its operation.
- **Drawing** (`OperationOverlay`, under the strategy markers): capture points as hexagons in the known owner's colour with their names and a ring of the team's own capture. Each route: a mark per step kind (deliver square with a drop, move ring, attack ring with ticks, scout triangle, capture double hexagon, guard diamond, wait gate, land H; colours as the markers'), legs still to go as chevrons marching toward the next step in its colour, walked legs dashed grey, the current step in turning brackets, "awaiting go" blinking over it, dashed tethers from each squad to where the operation is now. The picked operation and the draft are bright with numbers, kind captions, leg lengths and a name and state tag; the rest are faint (`ghost_alpha`). Editing adds the picked step's ring, insert handles, and a rubber band from the insert point to a ghost of the armed kind at the cursor. A wait or land step is a badge beside the spot before it (`RouteLayout`, shared with the clicks so the two agree). Chevrons and dashes are laid only along the part of a line that is on screen (`OperationGlyphs.on_screen_span`): a point just in front of the camera's plane projects hundreds of thousands of pixels away, and marks all the way there ran the renderer out of objects and froze the game in preparation.

## Settled
- Scout and move give the same order: a move already never stops to fight.
- A guard step holds until the go, so steps can follow it.

## Tried and passed on

## Known issues
- A unit that can't reach a spot (another land mass) is left out of the order and counts as done with a move.
- A land step waits as long as every pad is taken.
- A squad re-formed in the field gets a new id and so leaves its operation.
- Map: typing an operation name doesn't stop held camera pan keys. The list keeps no pick after NEW is cancelled. No key to delete a step (right click only).
