class_name MapCache
extends RefCounted
## Where a level's `MapBake` lives and whether it still matches what it was built from. The file sits in a `baked/`
## folder next to the heightmap PNG (not in git: any checkout makes its own on the first run). Its key covers the PNG's
## contents, every setting and the sun the build reads, and the sources of the scripts that build, so a change to any
## of them rebuilds. A new input to the build must be added to `key()`.

## Raise when the bake's layout changes in a way the script hashes wouldn't show.
const VERSION: int = 1
const FOLDER: String = "baked"
## The scripts whose code shapes the baked data.
const BUILDERS: Array[String] = [
	"res://levels/map_bake.gd", "res://levels/atoll/level_build.gd", "res://terrain/terrain_heights.gd", "res://terrain/heightmap_import.gd",
	"res://terrain/heightmap_png.gd", "res://terrain/terrain_chunks.gd", "res://terrain/terrain_chunk_mesh.gd",
	"res://terrain/terrain_light.gd", "res://terrain/terrain_shadow.gd", "res://water/shore_field.gd",
	"res://map/map_grid.gd", "res://map/land_regions.gd"]
## The `HeightmapStats` values the build reads.
const HEIGHTMAP_INPUTS: Array[StringName] = [&"min_height", &"height_range", &"import_spacing", &"chunk_cells",
	&"lod_step", &"submerged_depth", &"beach_height", &"rock_slope_deg", &"soil_height", &"deep_depth",
	&"light_shadow_softness", &"light_ao", &"light_ao_radius", &"tint_strength", &"tint_frequency"]


static func path_for(heightmap: HeightmapStats) -> String:
	var source: String = heightmap.source_path
	return source.get_base_dir().path_join(FOLDER).path_join(source.get_file().get_basename() + ".res")


## The key of a bake made now, or "" when the PNG can't be read (then nothing is loaded or saved). `level_inputs` are
## the level's own: the water's cover over the seabed and the grid's margin.
static func key(heightmap: HeightmapStats, map: MapStats, water: WaterStats, sun: DirectionalLight3D,
		level_inputs: Array) -> String:
	var png: String = FileAccess.get_md5(heightmap.source_path)
	if png.is_empty():
		return ""
	var parts: Array = [VERSION, png]
	for path: String in BUILDERS:
		parts.append(FileAccess.get_md5(path))
	for property: StringName in HEIGHTMAP_INPUTS:
		parts.append(heightmap.get(property))
	parts.append_array([map.cell_size, map.max_slope_deg, map.path_clearance, water.field_texel, water.field_reach])
	# Rounded, so float noise in the light's transform doesn't read as a new sun.
	parts.append(sun.global_transform.basis.z.snappedf(0.0001))
	parts.append_array(level_inputs)
	return var_to_str(parts).md5_text()


## Whether there is a file at `path` worth reading for this key.
static func may_load(path: String, wanted: String) -> bool:
	return not wanted.is_empty() and FileAccess.file_exists(path)


## `loaded` as a bake ready to use if it has this key, else null.
static func checked(loaded: Resource, wanted: String) -> MapBake:
	var bake := loaded as MapBake
	if bake == null or bake.key != wanted:
		return null
	bake.heights.adopt_decoded(bake.meters)
	return bake


## The bake at `path` if it has this key, else null. Always a fresh copy: a level edits its heights in place.
static func load_bake(path: String, wanted: String) -> MapBake:
	if not may_load(path, wanted):
		return null
	return checked(ResourceLoader.load(path, "", ResourceLoader.CACHE_MODE_IGNORE), wanted)


## Writes `bake` to `path`, on the main thread. The meshes' materials are runtime objects, so they are taken off for the
## save and put back.
static func save_bake(bake: MapBake, path: String) -> Error:
	var folder: String = path.get_base_dir()
	var error: Error = DirAccess.make_dir_recursive_absolute(folder)
	if error != OK:
		return error
	var ignore: String = folder.path_join(".gdignore") # The editor never needs to scan or import it.
	if not FileAccess.file_exists(ignore):
		FileAccess.open(ignore, FileAccess.WRITE)
	var taken: Array[Array] = []
	for mesh: ArrayMesh in bake.near_meshes + bake.far_meshes:
		if mesh != null:
			for surface: int in mesh.get_surface_count():
				taken.append([mesh, surface, mesh.surface_get_material(surface)])
				mesh.surface_set_material(surface, null)
	# Saved aside and renamed, so a run that dies mid-save leaves no half file.
	var aside: String = path.get_basename() + ".tmp.res"
	error = ResourceSaver.save(bake, aside, ResourceSaver.FLAG_COMPRESS)
	for entry: Array in taken:
		(entry[0] as ArrayMesh).surface_set_material(entry[1], entry[2])
	if error == OK:
		error = DirAccess.rename_absolute(aside, path)
	return error
