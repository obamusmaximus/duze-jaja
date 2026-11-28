# Optimization after the full-scale check

From the full-scale stress test (`debug/benchmark/stress.gd`). One step per session, in order. Each step: measure before and after with the stress test, keep behaviour the same, write the numbers in the mechanic's doc under "Measured", tick the step here.

## Measuring
`debug/benchmark/stress.gd` (the command lines and arguments are at the top of the file). It loads the isthmus with test units, keeps both motherships producing and carryalls delivering, tops up a 50-a-side fight and moves the other units. It speeds up production in memory, so it ends heavier than step 11 asks: about 250 to 300 units, up to 30 carryalls.
- **Compare runs back to back.** The same headless run drifted by about 1 ms over one session. The user's editor may be open (it was for the numbers below).
- **Profile mode** (`-- profile`) adds about 0.5 ms a tick. Its unit loop is a **copy** of `UnitRegistry` and `Unit.think`: keep it in step with them.
- **Rendered:** pass `--disable-vsync`. Even so, frames seem to be paced at about 120 a second (frozen-pass means sit near 8.4 ms), so don't trust differences below that. Metal reports no GPU time. Draw calls and the running frame times are the reliable figures.
- `draw` functions aren't in the profile: hide the node and compare.

## Where it stands (M1 8 GB, 2026-11-27)
- **Headless:** about 9.3 to 10.2 ms a tick, p99 about 13.5, worst about 22. In one profiled run: unit loop 5.9 (decide 2.1, targeting 1.3, integrate 1.2, hash 0.5), vision 1.0, `LampField` 0.4 and `FogView` 0.3 per frame, everything else 0.2 or less each.
- **Rendered, 1920 x 1080 window** (mean / p95 ms a frame, two runs): RTS view on the fight 16.3 to 16.7 / 18; RTS zoomed out 22 to 23 / 30; bird's-eye 22 to 26 / 30 to 35. **60 fps is missed in the last two.** A tick plus a frame of drawing is over 16.7 ms, so some frames run two ticks, which makes them slower still.
- **Drawing:** 1400 to 2400 draw calls, about 200 k primitives, 8900 to 10000 nodes. Render CPU 1.4 to 2.7 ms. Halving the 3D resolution changed almost nothing, so there is no sign of a pixel limit (within the pacing caveat).
- **Fine, leave alone:** memory (about 270 MB static, 240 MB video), load (about 4 s), paths (none left waiting; a single search can take 8 ms), vision, shots, production.
- **Not measured:** first person, several hundred units in one contact, the 8 GB machine in a long session.

## 1. The coverage sweep slows the main thread  [ ]
**Measured** (headless, `--fixed-fps 60`):
- Atoll idle after load: **6.9 ms a tick with sweeps, 2.3 without** (the same in two runs). An empty tree and a disabled level are both about 0.02.
- Stress: **10.15 against 8.97** (two runs each, within 0.03). The unit loop's own timer rises from 5.13 to 5.82 and vision's from 0.92 to 1.09, though neither changed.
- Rendered (one run each): the RTS fight view 16.65 with, 14.9 without, and frames over 16.7 ms fall from 44% to 5%. Bird's-eye 26.0 against 21.7 (an earlier run with sweeps gave 22.5). Zoomed out showed no clear difference.
- `CoverageMap.step_usec` reports only 0.02 ms, so its own counter misses all of this. The worker is busy about 160 ms a sweep, over half of one core.

**Cause not established.** Likely: GDScript on a worker contending with the main thread over shared objects (`_vision`, its stats, `_heights`, the static `LineOfSight`). Core scheduling and the engine's own use of `WorkerThreadPool` are the other candidates.
1. First tell them apart: swap the sweep for equally long busy work on locals only. If the slowdown goes, it is contention.
2. If contention: have `_sweep` touch only its own copies (stat values in locals, a packed height array, line of sight inlined or run on that array). That should shorten the sweep too. It repeats `Vision.sees_point`, so add a headless check that both give the same answer over many points.
3. If not: compare a low-priority long task with a dedicated `Thread`, or spread the sweep over ticks under a budget.

Don't change `coverage_interval` or `coverage_detail` (the user's tunables). **Done when:** idle and stress ticks with sweeps are within about 0.3 ms of without, and coverage looks the same.

## 2. Minimap  [ ]
`ui/components/minimap.gd` calls `queue_redraw()` every frame and redraws everything.
- `GRID_METRES` is 20, sized for the old 200 m map. On 3500 x 2000 m that is **about 275 `draw_line` calls a frame**, about 1.3 px apart: the grid shows as solid grey stipple.
- Plus one `draw_circle` per unit.
- Measured: hiding it drops about 200 to 270 draw calls, and the frozen-pass median frame fell by about 1.5 to 3.5 ms. The pacing caveat makes the milliseconds rough.

Fix: grid spacing from the map's size against the minimap's size in pixels (a `UiStats` tunable for the least spacing); grid and brackets in a layer redrawn only on resize or setup; blips batched (one `MultiMesh` or one triangle array) and redrawn at a fixed low rate. The view outline stays per frame. Check by screenshot.

## 3. One mesh per material in unit models  [ ]
Each surface is a draw call, and the imported models are split into many parts:

| Type | Mesh instances | Surfaces | Materials |
|---|---|---|---|
| IFV, tank | 13 | 13 | 5 |
| Trooper | 7 | 19 | 8 |
| Commando | 9 | 20 | 7 |
| Rover | 2 | 5 | 5 |
| Carryall, fighter, VTOL | 4 | 7 | 6 |

(The plate, marks and lamps come on top.) Merge each model into one `ArrayMesh` with a surface per material, once per scene, cached in `props/model_fit.gd` and shared by every unit of that type. Check first what depends on separate parts: `WorldMaterials.recolour` (team livery, live toggle), `FadeMaterials` in `UnitLook`, `ExplorerLook.fit_to`, `UnitLamps.fill`, the cockpit hiding the airframe. Parts that must move stay separate. **Done when:** draw calls per unit fall to about the material count, screenshots match, and fading and livery still work.

`MultiMesh` stand-ins per type at far zoom (`performance.md`, "Drawing") are a later step, only if zoomed-out views still miss 60 fps after steps 1 to 3.

## 4. Unit loop  [ ]
About 20 µs a unit a tick. These come from reading the code: **time each one before changing it**, and drop it if it is small.
- **Flyers:** deciding costs about 45 µs a flyer against about 11 for a ground unit (`unit.decide.air` 0.82 ms against `unit.decide.ground` 1.3 ms, with far fewer flyers). `FlightAutopilot._cruise_height` takes up to 24 ground samples a decision, each also checking every platform (`AirLayer.ground_height`).
- **View work inside the tick:** `FlightAutopilot.step` calls `set_hover` and `_lean` every tick, which runs `UnitLook._place_ground_parts` (four more height samples, a basis inverse, three or four transforms). It belongs in a view's `_process`, skipped when the unit isn't drawn (`CLAUDE.md`, simulation apart from views).
- **Targeting** (1.3 ms): `UnitTargeting._scan` asks `knows()` for each candidate as it goes, and that can walk several sight lines. Rank by the cheap tests first and ask `knows()` from the best down until one passes. Same picks, fewer sight lines.
- **Spatial hash** (0.5 ms rebuild, plus a query per deciding unit for separation): rebuilt from scratch each tick. Consider moving only units that changed bucket, and skipping separation for units at rest with no moving neighbour.

**Done when:** the stress unit loop is clearly lower and the same seed still gives the same fight (compare a `--fixed-fps 60` trace of deaths before and after).

## After this plan
Run the stress test again. If zoomed-out views still miss 60 fps: `MultiMesh` stand-ins, then the node count per unit (about 18 to 33).
