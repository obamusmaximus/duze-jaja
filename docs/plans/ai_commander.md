# Plan: AI commander

`match_trial.md` step 8, planned in detail because the user left the design to Claude and asked for something easy to iterate on, plus a debug overlay on 8. Built in one session. Design frame: `GAME_DESIGN.md` ("Commander AI": layered, hand-authored, utility-scored goals, orders only through `CommandIssuer`). No tunable values here: they live in `AiStats` (`tuning/ai_default.tres`, AI tab) and `UnitStats.ai_strength`.

## Decisions (Claude's, the user delegated them)
- **Layered, each layer one small script** (`ai/`), so a layer can be rewritten without touching the rest:
  1. **Picture** (`AiPicture`): what the AI is allowed to know, rebuilt each think as plain data. Its own squads and units; its team's contacts (`TeamVision.contacts`) and last-known records (weighted down with age); each capture point's owner *as the team knows it* (`owner_known_to`) and its own capture progress. Per point: own strength near it, estimated enemy strength near it (the threat), whether it is a frontier (linked to a point not its own). Never reads other teams' units, views, the camera or the selection.
  2. **Strategy** (`AiStrategy`): scores goals (utility AI) and keeps a reason string for each: **hold** a threatened own point, **push** one target at a time. Scores are plain numbers from weights in `AiStats`, so tuning changes behaviour without code.
  3. **Army** (`AiArmy`): turns goals into operations and assigns squads. Each goal is one operation the AI owns. The runner (`operations.md`) does the moving, delivering and capturing, so the AI never orders a unit directly.
  4. **Production** (`AiProduction`): spends the bank on squad presets chosen by need.
  5. **Commander** (`AiCommander`): the node; runs the layers every `think_interval` on the fixed tick (reaction time = the main difficulty knob), keeps the decision log, is the playtest probe.
- **Strength** is one number per unit: `UnitStats.ai_strength` (new, per type) × health fraction. Enemy units' health is unknown, so they count whole. Cheap and tunable; a weapon-based model can replace it later inside `AiPicture` alone.
- **Push = gather, then go.** The push operation is [move to a staging spot short of the target, wait for go, capture target, guard target]. The AI gives the go once the squads gathered there are at least `push_ratio` × the estimated defence; it adds squads while short; it calls the push off (and picks again) after `gather_timeout`, or retreats when its attack falls under `retreat_ratio`. A captured target leaves its squads guarding: they become that point's garrison.
- **Hold = reinforce.** A held point whose threat is over its own strength gets squads sent with [capture, guard] there (capture is instantly done while still held, and retakes it if lost).
- **Squad pool:** a squad is *busy* in a running operation the AI didn't start (the opening's), *committed* to an AI goal, a *garrison* when its operation stands at a guard step (or is done) at a point, or *free*. Free squads go first; then garrisons of interior points (every linked neighbour is own), then frontier garrisons beyond `garrison_keep`. Squadrons are pooled the same way and go along as escorts.
- **The lagoon (no links)** is pushed only by squads still aboard their carryalls (straight delivery, no staging).
- **Production** keeps `bank_reserve`, at most `max_queued` jobs, and picks from presets weighted in `AiStats`; it raises the anti-air weight when the known enemy air strength share passes `air_threat_share`.
- **Openings:** `IsthmusOpenings` becomes side-agnostic (point roles mapped per team), with four plans; the AI picks one per trial (seeded by `opening_seed`, 0 = random). The player's default stays as before.
- **Who is AI:** in a trial every team but the player's (`AtollLevel._ai_teams()`, overridable for step 9's AI against AI). The opening plays, then the AI takes over: it leaves the opening's operations running and picks their squads up as they finish.
- **Debug overlay** (`debug/ai_view/`, `debug_show_ai`, key 8; the map grid view moves to F4): in the RTS and bird's-eye views, off in the cockpit. Per capture point: owner as the AI knows it, own vs threat bars, hold and push scores. The push: target, staging spot, gather ring (strength against need), state. Lines from each AI squad to its goal with a role tag. The AI's contacts (dots) and last-known records (faint). Recent orders as fading arrows. A side panel: team, opening, bank, current goals with score and reason, the last decisions with match time. All AI teams in their colours.
- **Playtest log:** event `ai_decision` (what, goal, score, reason) for every choice; a small snapshot (goals, bank).

## Steps (one session)
1. [x] `AiStats` + `ai_default.tres` (AI tab), `UnitStats.ai_strength` in each unit `.tres`.
2. [x] Picture, strategy, army, production, commander; side-agnostic openings; wiring in the level.
3. [x] Overlay on 8, map grid on F4, `KeyCatalog` row.
4. [x] Headless: a trial with prep 0 against the AI for several match minutes (it produces, pushes with a go, holds, logs decisions, no errors); a short AI-against-AI run as a smoke test; tick cost. A windowed screenshot of the overlay.
5. [x] `docs/mechanics/ai.md`, glossary, `STATUS.md`, tick step 8.

## Later (not in this step)
- Influence grids from the map grid instead of per-point pictures, if per-point proves too coarse.
- Raids and air missions, carryall drops behind the line, the Explorer, abilities.
- The friendly delegate in first person reading the player's guidelines.
- Difficulty presets as `.tres` variants of `AiStats`.
