class_name RouteLayout
extends RefCounted
## Where an operation's steps fall on screen this frame (`docs/mechanics/operations.md`, "The map"), shared by what
## draws routes (`OperationOverlay`) and what clicks on them (`OperationMap`), so the two always agree. A step with a
## spot sits on it; a wait or land step is a badge beside the last spot before it. Legs join consecutive spots.

## Screen point per step (`Vector2.INF`: off screen, or nothing to stand beside).
var points := PackedVector2Array()
## Per step, whether it sits on its own spot (not a badge).
var spotted: Array[bool] = []
## One leg per step with a spot after the first: the index of the step it leads into.
var legs := PackedInt32Array()
## The leg's two ends on screen, in step with `legs`.
var leg_from := PackedVector2Array()
var leg_to := PackedVector2Array()
## The leg's length on the ground, metres.
var leg_metres := PackedFloat32Array()


## Lays out `steps` through the viewport's camera. `badge_px` is the gap between badges beside a spot.
func build(steps: Array[OperationStep], viewport: Viewport, projector: StrategyProjector, badge_px: float) -> void:
	points.clear()
	spotted.clear()
	legs.clear()
	leg_from.clear()
	leg_to.clear()
	leg_metres.clear()
	var anchor := Vector2.INF
	var anchor_world := Vector3.INF
	var badges: int = 0
	for i: int in steps.size():
		var step: OperationStep = steps[i]
		if OperationStep.has_spot(step.kind):
			var at: Vector2 = projector.to_screen(viewport, step.position)
			if anchor_world.is_finite():
				legs.append(i)
				leg_from.append(anchor)
				leg_to.append(at)
				leg_metres.append(Vector2(step.position.x, step.position.z).distance_to(Vector2(anchor_world.x, anchor_world.z)))
			anchor = at
			anchor_world = step.position
			badges = 0
			points.append(at)
			spotted.append(true)
		else:
			badges += 1
			points.append(anchor + Vector2(badge_px * badges, -badge_px * 0.8 * badges) if anchor.is_finite() else Vector2.INF)
			spotted.append(false)


func size() -> int:
	return points.size()


## The step whose node holds `screen` (nearest within `radius`), or -1.
func step_at(screen: Vector2, radius: float) -> int:
	var best: int = -1
	var best_distance: float = radius
	for i: int in points.size():
		if points[i].is_finite() and points[i].distance_to(screen) <= best_distance:
			best_distance = points[i].distance_to(screen)
			best = i
	return best


## The index into `legs` whose middle is within `radius` of `screen`, or -1. Legs shorter than `min_px` don't count.
func leg_at(screen: Vector2, radius: float, min_px: float) -> int:
	for i: int in legs.size():
		if not (leg_from[i].is_finite() and leg_to[i].is_finite()):
			continue
		if leg_from[i].distance_to(leg_to[i]) >= min_px and leg_middle(i).distance_to(screen) <= radius:
			return i
	return -1


func leg_middle(leg: int) -> Vector2:
	return (leg_from[leg] + leg_to[leg]) * 0.5
