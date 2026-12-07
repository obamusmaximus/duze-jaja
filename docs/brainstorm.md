# Brainstorm

What's being mulled over, parked, or still open. **Nothing here is decided**: once something is decided it moves to `GAME_DESIGN.md` and is deleted here. Lessons from other games: `docs/prior_art.md`. Design discussions update this file every turn, in place. No tunable values (name the parameter).

_Last updated: 2026-11-29_

## Build order
Moved to `docs/plans/match_flow.md` (the plan fresh sessions read).

## Match trial (open points)
Build order: `docs/plans/match_trial.md`. Decisions: `GAME_DESIGN.md`.

**Awaiting the user** (the plan assumes the leaning until told otherwise)
- **Supply: who pays** for the replacements a guarding squad gets? Built this way until told otherwise (`docs/mechanics/match.md`; the per-squad switch has no HUD yet). Leaning: the commander, at the normal price, automatically, switchable per squad; free defenders would be static defences under another name. And they keep arriving while the point is attacked.
- **Preparation timer:** built this way until told otherwise (`docs/mechanics/match.md`): a tunable `prep_time`, long for trials, the last plan filled in, a READY button; on time out the plan is played as it stands.

**Leanings built into the plan**
- Unspent opening money stays in the bank.
- Fighters and VTOLs mix in one squadron (built, step 3).
- A mixed selection makes a squad and a squadron; a unit is in one at a time.
- A bubble blocks shots crossing its shell both ways, for both teams.

**Watch in trials**
- The bubble is far wider than any ground weapon's range, so blocking fire mostly matters against air, beams and the rim. Guarding behaviour decides whether a defence holds.
- One surviving defender holds up a capture (the contest rule). One lone unit anywhere holds off a win, the lagoon point (carryall access only) included.
- Static defences anywhere (leaning: none; they let a commander defend without managing units).
- Load: a large opening for both sides, and the isthmus has had no full-fight stress test.

## Next direction: more fights (discussion 2026-11-29)
**The problem in trials:** a match comes down to racing a few grunts to every point; the AI makes too little pressure and fights hardly happen. Decided this round (in `GAME_DESIGN.md`): radar towers on held points, artillery (orbital ray, forms up at the rear), the escort order, the carryall deploy (searchlights, H to return, Shift-click in its list), commander alert sounds, RTS micro that hands squads back to their operation, a selected unit's operation drawn on the map, and earned carryall drops (more flak, longer reach, or frailer carryalls).

**Why races win now (diagnosis):** capturing is cheap and any unit does it; a point is worth only its place in the win condition; the AI only commits with a strength margin (`push_ratio`, `gather_timeout`, `retreat_ratio`), so it avoids even fights; the map is big for the number of squads. The radar towers and the earned carryall drops answer part of it.

**Turned down:** lattice capture (only linked points capturable); one continuous zoom joining the RTS and bird's-eye views; fight metrics in the AI timeline (overengineered).

**Still open (not yet discussed by the user):**
- **Who captures:** infantry only, or a capture speed per unit type.
- **What a point gives** besides its radar tower: command points for commander abilities, a forward spawn.
- **Neutral garrisons** on the middle points.
- **AI pressure:** several goals at once, raids, hunts of squads in the open, counter-attacks, an `aggression` tunable, spending the bank. Leaning: pacing from tunables, not a director that knows the real picture (parity).
- **Squad roles and formations** beyond the artillery rule (front, line, screen; the slowest member's speed).
- **Doctrine presets:** the AI building task forces by goal instead of drawing presets by weight.
- **More units:** anti-tank infantry, a scout or radar vehicle, the artillery VTOL.
- **Commander abilities** (RA3 protocols, Generals powers, CoH doctrines): scan, strike, smoke, recon drone, emergency drop; paid with command points and cooldowns; the AI uses them too.
- **First person in every unit:** grunts first (the ping wheel needs them), then tanks, then artillery.

## Open: next decisions
- **Last-known marks** (`match_flow.md` step 5e): how long ghosts and the heatmap last, and whether seeing the spot empty clears them.
- **Lights as territory** (leaning): the lights of carryalls, Explorers and bases as the visual signature of the ground "our" side controls, against the night. A first version is in (`docs/mechanics/lamps.md`): how much further to take it is open, e.g. for capture points and base areas (`match_flow.md` step 4).
- **Terrain shadow on units:** step 3 starts with none. Add a faint one only if units look pasted onto shadowed ground in the cockpit?
- **Operation phases:** what starts each phase: the previous phase finishing, a rendezvous, or the commander's "go code" (Rainbow Six planning)? Maybe all three.
- **Aircraft ammo:** do aircraft land to rearm (gives airfields a purpose, as in RA3), or only to repair?
- **Flight key:** S is `order_stop`; Ctrl+S or another key?
- **The Explorer:** built on the mothership's Explorer pad (decided); no limit for now.
- **Firing and signature:** firing breaks cloak (decided); whether it also raises signature is undecided.
- **Death of an inhabited unit:** what the player does next (pick another unit at once? a delay?), and whether there's any cost.
- **Commander orders on a player's unit:** does an order to a player-inhabited unit show as an objective, override nothing, or get refused?
- **Morale or retreat** (Total War, Company of Heroes): fights end in a rout rather than a wipe; makes last stands readable and slows snowballing.
- **Air by zone mission** (Hearts of Iron): assign squadrons to a region and a mission (air superiority, close support, interdiction) as macro control, beside direct orders.
- **What channels fights on a big map** (Planetside's lattice): capture point links, lanes, land bridges.
- **AI quality plan:** every AI-filled hybrid is judged by its AI; the AI commander and squad AI likely need their own plan early (`docs/prior_art.md`, section 4).
- **Play Silica** (both roles) before building operations: the closest existing game.
- **The 30-second loops** (decided as a principle in `GAME_DESIGN.md`, "Match pacing"); first sketches to test against:
  - *Grunt-squad leader:* ping a target, your squad engages, you take cover, a teammate drops, you rally them to the next cover, then a lull while advancing.
  - *Pilot:* strafing run, break off, evade anti-air, loop back or land to repair, a calm stretch of flying to the next target.
  - *Commander:* glance at the front lines and alerts, top up production, steer one operation's next phase, then a quiet moment to plan.
- **Comebacks:** a 30-minute match with room to bounce back needs a brake on snowballing (morale, retreat, how the win condition plays out, held points not too hard to retake). Which ones?

## Player incentives (parked; multiplayer)
First-person players need reasons to follow the strategy. Real-time "move here, stay here" orders from the commander won't do it (an AI can follow those, so why be in the seat?). What we have: a lone player can't achieve much off-strategy (decided), operations give purpose, leading a squad makes a player matter, special units give agency inside the strategy. Still to design: the squad, company and division play that makes each player feel like part of a well-oiled machine whose task wouldn't get done without them; whether anything is scored or rewarded.

## Special units for players (leaning)
Units meant to nearly always be played by a player, so they feel like a big deal, like the C&C commandos (mow down infantry, special abilities). They still serve the commander's strategy. The AI can drive them (parity), but they're designed around a human's decisions. Open: how many per side, what they cost, what they're good at besides killing infantry (sabotage, demolition, scouting, calling in strikes).

## Capture points (rough idea)
What's built is in `docs/mechanics/capture.md`. Open: what else the bubble does (a base area, a forward spawn), whether it later produces units, and whether the contest, drain and flip rules hold up in play. Tickets are set aside.
- **Base area as one concept:** a captured point, a deployed Explorer and later forward bases each open a base area (`Explorer.base_at` exists). Buildings work only inside one; streams would start from one; a base shares its detection with units linked to it.

## Buildings (undecided)
Options: C&C base building, functional buildings found and captured on the map, or mobile units like the Explorer replacing them. Leaning: preset structures placed only inside a base area, delivered from the mothership by air; capture points come with one prebuilt structure (not a defence); the Explorer covers mobile basing. A full C&C base build would fight the flat income. For now: primitive building presets with unit production.

## Airfield and pads (steps 1 and 2 of `docs/plans/match_flow.md`)
- An airfield is six helipads with hangars. Flyers land there to repair if a pad is free: left-click on the airfield, or a "seek the nearest airfield" command (also from first person, through the autopilot). Landing: fly to the hover point over a free pad, descend quickly. All flyers count as VTOL for this in v1; runways, takeoff and landing are a second iteration.
- A separate production window loads the Explorer with units, air units included (not carryalls yet).
- A hangar count per airfield could cap air units (C&C).

## Squadrons (details open)
Decided: a group of flyers is a squadron and always flies in a V (`GAME_DESIGN.md`, "Squads"); built in `match_trial.md` steps 3 and 4.
- J on a selected squadron inhabits the leader. Targeting stays per unit, but they attack the same target when ordered in the RTS view, or on a command from the first-person leader (later).
- Open: mixed types (see "Match trial"), what the others do when a player leaves the leader seat.

## Parked
- **Unit stream (MOBA creeps):** forward bases and capture points produce units automatically and send them along an advance marker set by the commander; constant pressure, a fight that's always there, a cushion so a real advance needs effort. Liked, but later. Notes when it's picked up: ground units can't cross water (needs land links); the stream eats the unit budget (needs a live cap per source); free streams per captured point snowball; leaning that stream units are plain basic units. References: Castle Fight, Supreme Commander factory repeat and ferry routes, Hearts of Iron battle plans.
- **Supply lines:** carryalls ferrying stock from the mothership to forward bases automatically, so raiding them matters (the covert-jets idea). We don't know what supply does yet; park.
- **Company commanders:** a rank below the strategist who carries out single operations (the strategist outlines patrol, escort, assault; the company commander's style sees it through). Keeps a chain of command. For now the commander does both.
- **Naval units** that ferry ground units between islands, and naval play of its own.
- **Bridges / a new heightmap map** joined by land.
- **Trees and cover** that lower a unit's signature.

## Moments we want the systems to produce
The target is a sandbox where small, local, dynamic fights happen across a large battlefield and make "trailer moments" naturally, seen at true scale from the ground. Commanders are always a little busy holding the front lines, with the rest of their attention on proactive special operations, which is where first-person players want to be. Test the design against these:
- A night assault on an underdefended Explorer outpost found by scouts: charging in from a distance under its towering silhouette, covering ground before the outpost detects you.
- A last stand at a hardpoint turned by the cavalry: a fighter strafing run takes out most of the attackers.
- An escort: ground units and VTOLs protecting two fragile carryalls flying round the mountain to drop expensive units in the enemy's backline.
- A covert flight of jets sneaking round the map to hit carryalls flying in from the enemy mothership.
- A commander's gamble: an Explorer pushed deep into the enemy half at match start, betting the enemy spent on scouting instead of firepower.

What these need: detection by signature and terrain, night lighting, readable travel times, alerts reaching the commander, expensive cargo that dies with its carryall (open question in `GAME_DESIGN.md`, "Carryalls"), physical traffic worth raiding, a vulnerable Explorer deploy.

## Time-to-kill (direction, not tuned)
Varies by armor matchup. A rifle kills infantry quickly (orient on Battlefield or Destiny); infantry without anti-tank weapons loses to a tank; anti-tank kills a tank quickly. Fight length comes from numbers, cover, formations and reinforcements, not high health. Two squads meeting: settled in 10 to 15 seconds if lucky, a minute or two if not, then reinforcements arrive for both sides.

## Older open questions (moved from `GAME_DESIGN.md`)
- **Economy:** the flat income is a leaning; how it's handed out if there are several commanders is open.
- **Look:** how the world art shows scale (detail density, slow heavy motion) against the style guide's flat look.
- **Map elements to keep in mind when sculpting** (size and land links are decided and built as the isthmus level): level capture sites with two or three approaches; a lattice of fronts with cross links; high ground over points, valleys and reverse slopes to sneak through; a mountain to fly round and gullies to fly low in; islets beside the carryall lanes for raiders; exposed and sheltered Explorer deploy spots; landing clearings near points; gentle beaches and deep water for naval units later; landmarks that read from the bird's-eye view; room for trees. Open: openings from the lagoon to the sea for naval units (the two links close it).
- **Capture points:** whether radar arrays and launch platforms do different things.
- **Forward bases:** can they be shot down in transit, moved once placed, rebuilt after they're lost? Where may they be placed? How much income do they cost?
- **Mothership relocation and naval drops:** when and how a mothership moves, and what it drops on the water.
- **Mothership assault:** how points open it up, and what "winning" it means (destroyed, boarded, captured).
- **Modes besides multiplayer:** AI skirmish, campaign missions?
- **Networking model:** server-authoritative is the leaning; confirm before networking is built. Hosting: a player, dedicated servers, or both?
- **Strategy view:** what the strategy outlines (guidelines, Leitlinien) can say, and how the AI reads them.
- **Time:** what pause and slow time do in multiplayer, and whether slow time becomes a mechanic.
- **Ground changing under units:** fall, die or get pushed out?
