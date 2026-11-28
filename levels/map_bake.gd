class_name MapBake
extends Resource
## A heightmap level's built map, saved so a run can open it instead of computing it (`docs/mechanics/heightmap.md`,
## "Baked map"): the heights, the chunk meshes, the terrain shadow, the shore field and the map grid, all as they stand
## right after a build and before a match changes anything. Plain data; `MapCache` writes and reads it. The ground's
## baked vertex colours are inside the meshes, and each mesh surface is named after its palette role (materials are
## made at load).

## What it was built from (`MapCache.key()`); a different key means it is out of date.
@export var key: String = ""

@export var heights: TerrainHeights
## `heights` decoded to metres.
@export var meters: PackedFloat32Array

## Per chunk, row by row along x: its highest sample, whether it is drawn, and its meshes (null for none).
@export var chunk_tops: PackedFloat32Array
@export var chunk_drawn: PackedByteArray
@export var near_meshes: Array[ArrayMesh] = []
@export var far_meshes: Array[ArrayMesh] = []

@export var shadow_mask: PackedByteArray
@export var shadow_peak: float = 0.0

## `ShoreField`'s image, as its raw bytes.
@export var shore_texels: PackedByteArray

@export var grid_bounds: Rect2
@export var grid_heights: PackedFloat32Array
@export var grid_blocked: PackedByteArray
@export var grid_walkable: PackedByteArray
@export var region_labels: PackedInt32Array
@export var region_count: int = 0
