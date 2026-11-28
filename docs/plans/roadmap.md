# Roadmap: what to build next

The one place that says what the next session builds. It stays and is updated in place: when a step lands, tick it in its plan and move **Next step** below on. A new session starting work reads this, then the plan step it names, and nothing else from the plans.

## Next step
**`match_trial.md` step 9: AI against AI** (step 8, the AI commander, is built: `ai_commander.md`). The user moved this plan ahead of the optimization work. After the plan: `optimization.md`, then `match_flow.md` step 4 (base areas, written out with the user first).

## Plans, in order
| Plan | State |
|---|---|
| `groundwork.md` | Done. |
| `battlefield.md` | Done (step 11 run as a scripted stress test). |
| `match_trial.md` | Active: a whole match against an AI commander. |
| `optimization.md` | Waiting: what the stress test found, four steps. |
| `explorer.md` | Done (built out of order at the user's request): the Explorer, flying forward base. |
| `flight.md` | Done: air layer, inhabit (J), first-person flight model and HUD, unit abilities (F). |
| `match_flow.md` | Waiting: the match-flow build order; next is the rest of step 4 (base areas). |

## After the active plan
Candidates are listed at the end of each plan ("After this plan") and in `backlog.md`. Pick the next plan with the user before writing it.

## Rules for this file
- Keep it short: a pointer, not a plan. Steps and their detail live in the plan files.
- Name the exact step (plan and number), so a session can start without asking.
- When a plan finishes, mark it done in the table and point **Next step** at the next plan's first step.
