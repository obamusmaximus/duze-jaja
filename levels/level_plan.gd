class_name LevelPlan
extends RefCounted
## What a battlefield level means to put where (x, z in metres): its capture points, which of them neighbour each
## other, and named places. The level stands its capture markers on the points and the Krita reference layers
## (`ReferenceLayer`) draw all of it, so a painter sees the plan under the brush.

## Capture point names and spots, in step with each other.
var point_names := PackedStringArray()
var points := PackedVector2Array()
## Pairs of point indices that neighbour each other (the lattice).
var links: Array[Vector2i] = []
## Named places that are not capture points (a land link, say): name to spot.
var places: Dictionary = {}


func add_point(point_name: String, at: Vector2) -> void:
	point_names.append(point_name)
	points.append(at)
