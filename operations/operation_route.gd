class_name OperationRoute
extends RefCounted
## The route helper (`docs/mechanics/operations.md`): capture steps along the lattice of capture points
## (`LevelPlan.links`), from where a squad is to the point it is to take.


## Capture steps from the point of `plan` nearest `from` to the point `to_index`, along the shortest way over the links,
## leaving out the points in `held` (indices the team already owns). A point with no way there over the links gives
## just that capture. Empty if `to_index` is held and nothing lies before it, or is no point.
static func captures(plan: LevelPlan, from: Vector3, to_index: int,
		held: PackedInt32Array = PackedInt32Array()) -> Array[OperationStep]:
	var out: Array[OperationStep] = []
	if to_index < 0 or to_index >= plan.points.size():
		return out
	var path: PackedInt32Array = _path(plan, Vector2(from.x, from.z), to_index)
	for index: int in path:
		if not held.has(index):
			var at: Vector2 = plan.points[index]
			out.append(OperationStep.make(OperationStep.Kind.CAPTURE, Vector3(at.x, 0.0, at.y)))
	return out


## Dijkstra from the target back over the links, then forward from the linked point nearest `from`.
static func _path(plan: LevelPlan, from: Vector2, to_index: int) -> PackedInt32Array:
	var cost: Dictionary = {to_index: 0.0}
	var toward: Dictionary = {} # Point to the next one on its way to the target.
	var open: Array[int] = [to_index]
	while not open.is_empty():
		var best: int = 0
		for i: int in range(1, open.size()):
			if cost[open[i]] < cost[open[best]]:
				best = i
		var here: int = open[best]
		open.remove_at(best)
		for link: Vector2i in plan.links:
			if link.x != here and link.y != here:
				continue
			var next: int = link.y if link.x == here else link.x
			var total: float = cost[here] + plan.points[here].distance_to(plan.points[next])
			if not cost.has(next) or total < cost[next]:
				cost[next] = total
				toward[next] = here
				open.append(next)
	# Start at the nearest point that has a way there.
	var start: int = to_index
	for index: int in cost:
		if from.distance_squared_to(plan.points[index]) < from.distance_squared_to(plan.points[start]):
			start = index
	var path := PackedInt32Array([start])
	while start != to_index:
		start = toward[start]
		path.append(start)
	return path
