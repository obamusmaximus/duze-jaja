# AGENTS.md

Entry point for any coding agent (or person) taking over this project. The rules and the state live in two files that are shared by every agent; this one only says how to use them.

## Read first, in this order
1. **`CLAUDE.md`**: the project's rules. The name is historical: it applies to every agent. Conventions, workflow, glossary.
2. **`STATUS.md`**: where each mechanic stands, what is next, engine gotchas. Claude Code loads it through the `@STATUS.md` line at the end of `CLAUDE.md`; **other tools must open it themselves.**
3. **`docs/plans/roadmap.md`**: the next step to build, and the plan it belongs to.

Then only what the task needs: the mechanic's doc in `docs/mechanics/` and the scripts it lists. `README.md` has the setup, the folder map and the index of all docs.

## Taking over work
- Run `git status`, `git log --oneline -10` and `git branch -vv` first: the branch in use and unpushed commits are in git, not in the docs. Keep changes you didn't make.
- Run the clean-run check (`README.md`, "Run and check") before you change anything, so you know the starting point is good.
- Take the step the roadmap names, unless the user asks for something else. One plan step per session.
- The design is settled in `GAME_DESIGN.md`. What is still open is in `docs/brainstorm.md`: ask the user, don't decide it in code.

## Handing over
Leave the project so that the next agent needs no chat history:
1. The mechanic's doc matches the code ("How it works", "Settled", "Tried and passed on", "Known issues"). Rules: `docs/mechanics/README.md`.
2. `STATUS.md` has the mechanic's current line.
3. The plan step is ticked and `docs/plans/roadmap.md` points at the next one. Unfinished: write under the step what works and what is left.
4. Anything learned the hard way is in a doc, not only in a tool's private memory or a temporary folder. A test harness worth running again goes in `debug/`.

## Where `CLAUDE.md` is tool-specific
- "Session" means one working conversation, "subagent" any helper agent you can start.
- "No Claude attribution in git" means no AI attribution at all: no co-author or "generated with" lines, whichever agent you are.
- `.claude/worktrees/` holds Claude Code's git worktrees, copies of this repository on other branches. Leave them out of searches and don't edit them.
