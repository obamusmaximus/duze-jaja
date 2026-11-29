class_name Formation
## Spreads a group move into a loose block around the clicked point, facing the way the group travels, so units
## don't all head for one spot.


## The place of the `index`th member of a squadron's V from its leader (0, the leader), flying along `forward`:
## rows `back` apart, each a further `side` out, left and right by turns.
static func v_offset(index: int, forward: Vector3, back: float, side: float) -> Vector3:
	var row: int = (index + 1) / 2
	var hand: float = -1.0 if index % 2 == 1 else 1.0
	return -forward * (row * back) + forward.cross(Vector3.UP) * (hand * row * side)


## One destination per unit, in the order of `from` (the units' positions). Rows run across the travel direction,
## front row first; the units nearest the goal take the front row, sorted left to right within each row, so paths
## cross little. Units flagged in `rear` (1; artillery, `UnitStats.rear_rank`) take the rows behind all the others.
static func slots(from: PackedVector3Array, target: Vector3, spacing: float,
		rear := PackedByteArray()) -> PackedVector3Array:
	var count: int = from.size()
	var result := PackedVector3Array()
	result.resize(count)
	if count == 0:
		return result
	if count == 1:
		result[0] = target
		return result
	var centre := Vector3.ZERO
	for point: Vector3 in from:
		centre += point
	centre /= count
	var forward: Vector3 = target - centre
	forward.y = 0.0
	forward = forward.normalized() if forward.length() > 0.01 else Vector3.FORWARD
	var right: Vector3 = forward.cross(Vector3.UP)
	var columns: int = ceili(sqrt(float(count)))
	var rows: int = ceili(float(count) / columns)
	# Units by how far forward they are, frontmost first; the rear rank after all the rest.
	var order: Array = range(count)
	var back: Callable = func(i: int) -> bool: return i < rear.size() and rear[i] != 0
	order.sort_custom(func(a: int, b: int) -> bool:
		if back.call(a) != back.call(b):
			return back.call(b)
		return from[a].dot(forward) > from[b].dot(forward))
	var placed: int = 0
	for row: int in rows:
		var in_row: int = mini(columns, count - placed)
		var members: Array = order.slice(placed, placed + in_row)
		members.sort_custom(func(a: int, b: int) -> bool: return from[a].dot(right) < from[b].dot(right))
		var ahead: float = ((rows - 1) * 0.5 - row) * spacing
		for column: int in in_row:
			var across: float = (column - (in_row - 1) * 0.5) * spacing
			result[members[column]] = target + forward * ahead + right * across
		placed += in_row
	return result
