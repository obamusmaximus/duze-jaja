class_name UnitSpatialHash
extends RefCounted
## Finds units near a point fast: units bucketed by a coarse square grid, rebuilt once per physics tick. Queries fill
## a caller-owned array, so the hot path allocates nothing.

var _cell: float
## Vector2i bucket to Array[Unit]. Holds only the buckets that have units: one left empty by a rebuild is dropped, so
## the cost follows the unit count, not how much of the map units have crossed.
var _buckets: Dictionary = {}
## The keys of `_buckets`, as the last rebuild filled them.
var _used: Array[Vector2i] = []
var _filling: Array[Vector2i] = []


func _init(cell_size: float) -> void:
	_cell = cell_size


func rebuild(units: Array[Unit]) -> void:
	for key: Vector2i in _used:
		(_buckets[key] as Array).clear()
	_filling.clear()
	for unit: Unit in units:
		if not unit.alive:
			continue
		var key: Vector2i = _key(unit.global_position)
		var bucket: Variant = _buckets.get(key)
		if bucket == null:
			bucket = []
			_buckets[key] = bucket
		if (bucket as Array).is_empty():
			_filling.append(key)
		(bucket as Array).append(unit)
	for key: Vector2i in _used:
		if (_buckets[key] as Array).is_empty():
			_buckets.erase(key)
	var last: Array[Vector2i] = _used
	_used = _filling
	_filling = last


## Fills `out` with the living units whose centre (x, z) lies within `radius` of `point`.
func query(point: Vector3, radius: float, out: Array[Unit]) -> void:
	out.clear()
	var low: Vector2i = _key(point - Vector3(radius, 0.0, radius))
	var high: Vector2i = _key(point + Vector3(radius, 0.0, radius))
	var limit: float = radius * radius
	for y: int in range(low.y, high.y + 1):
		for x: int in range(low.x, high.x + 1):
			var bucket: Variant = _buckets.get(Vector2i(x, y))
			if bucket == null:
				continue
			# A unit can die or board a hold, and be freed, before the next rebuild. Check it before typing it:
			# assigning a freed instance to a `Unit` is an error.
			for entry: Variant in bucket:
				if not is_instance_valid(entry):
					continue
				var unit: Unit = entry
				if not unit.alive:
					continue
				var dx: float = unit.global_position.x - point.x
				var dz: float = unit.global_position.z - point.z
				if dx * dx + dz * dz <= limit:
					out.append(unit)


func _key(point: Vector3) -> Vector2i:
	return Vector2i(floori(point.x / _cell), floori(point.z / _cell))
