class_name TuningFields
extends RefCounted
## Debug: reflects on a tuning Resource's exported properties to build its rows (`TuningRow`). Its key settings
## (`TuningCatalog.key_settings`) come first under KEY SETTINGS; each `@export_group` becomes a foldable section with
## the rest, folded when there are key settings. No resource needs to be registered: add an `@export` to a stats
## script and it shows up here.


## A column of `resource`'s rows. `on_hover(row)` runs when a row is hovered or its editor focused.
static func build(resource: Resource, favourites: TuningFavourites, on_hover: Callable) -> Control:
	var column := VBoxContainer.new()
	column.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	column.theme_type_variation = &"TuningTightV"
	var active: Array[Control] = []
	var tooltips: Dictionary = read_tooltips(resource.get_script() as Script)
	var key: Array[StringName] = TuningCatalog.key_settings(resource)
	var infos: Dictionary = {}
	for info: Dictionary in get_editable_properties(resource):
		infos[StringName(info["name"])] = info
	var key_rows: Array[TuningRow] = []
	for prop: StringName in key:
		if infos.has(prop):
			var row: TuningRow = TuningRow.make(resource, infos[prop], str(tooltips.get(String(prop), "")), true,
					favourites, on_hover, active)
			if row != null:
				key_rows.append(row)
	if not key_rows.is_empty():
		column.add_child(_caption("KEY SETTINGS"))
		for row: TuningRow in key_rows:
			column.add_child(row)
	var group_title: String = "General"
	var body: VBoxContainer = null
	for info: Dictionary in get_editable_properties(resource, true):
		if int(info["usage"]) & PROPERTY_USAGE_GROUP:
			group_title = str(info["name"])
			body = null # The section is only made once a row needs it, so empty groups don't show.
			continue
		if key.has(StringName(info["name"])):
			continue
		var row: TuningRow = TuningRow.make(resource, info, str(tooltips.get(str(info["name"]), "")), false,
				favourites, on_hover, active)
		if row == null:
			continue
		if body == null:
			var section := FoldableContainer.new()
			section.title = group_title.to_upper()
			section.folded = not key_rows.is_empty()
			body = VBoxContainer.new()
			section.add_child(body)
			column.add_child(section)
		body.add_child(row)
	return column


## Rows for `props` of `resource` only, in that order (Favourites, search results), sharing `active`.
static func rows_for(resource: Resource, props: Array[StringName], favourites: TuningFavourites, on_hover: Callable,
		active: Array[Control]) -> Array[TuningRow]:
	var tooltips: Dictionary = read_tooltips(resource.get_script() as Script)
	var key: Array[StringName] = TuningCatalog.key_settings(resource)
	var infos: Dictionary = {}
	for info: Dictionary in get_editable_properties(resource):
		infos[StringName(info["name"])] = info
	var out: Array[TuningRow] = []
	for prop: StringName in props:
		if infos.has(prop):
			var row: TuningRow = TuningRow.make(resource, infos[prop], str(tooltips.get(String(prop), "")),
					key.has(prop), favourites, on_hover, active)
			if row != null:
				out.append(row)
	return out


static func _caption(text: String) -> Label:
	var caption := Label.new()
	caption.text = text
	caption.theme_type_variation = &"TuningMuted"
	return caption


## The script-defined properties of `resource` in declaration order. With `with_groups` the
## `@export_group` markers are included, as entries whose usage has PROPERTY_USAGE_GROUP.
static func get_editable_properties(resource: Resource, with_groups: bool = false) -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	for info: Dictionary in resource.get_property_list():
		var usage: int = info["usage"]
		if with_groups and usage & PROPERTY_USAGE_GROUP:
			result.append(info)
		elif usage & PROPERTY_USAGE_EDITOR and usage & PROPERTY_USAGE_SCRIPT_VARIABLE:
			result.append(info)
	return result


## Copies every editable value from `source` into `target` (used to reset to what is saved on disk).
static func copy_values(source: Resource, target: Resource) -> void:
	for info: Dictionary in get_editable_properties(target):
		var prop: String = info["name"]
		var value: Variant = source.get(prop)
		if value is Array or value is PackedFloat32Array:
			value = value.duplicate()
		target.set(prop, value)
	target.emit_changed()


## Slider (min, max, step). A range hint wins; otherwise it spans from 0 to three times the current value.
static func slider_range(prop: String, info: Dictionary, value: float, is_int: bool) -> Vector3:
	if int(info["hint"]) == PROPERTY_HINT_RANGE:
		var parts: PackedStringArray = str(info["hint_string"]).split(",")
		if parts.size() >= 2:
			var step: float = float(parts[2]) if parts.size() >= 3 and parts[2].is_valid_float() else (1.0 if is_int else 0.001)
			return Vector3(float(parts[0]), float(parts[1]), step)
	if prop.ends_with("_db"):
		return Vector3(-60.0, 12.0, 0.5)
	var high: float = maxf(absf(value) * 3.0, 10.0 if is_int else 1.0)
	var low: float = 0.0 if value >= 0.0 else -high
	if value < 0.0:
		high = 0.0
	if is_int:
		return Vector3(low, high, 1.0)
	var step: float = pow(10.0, floorf(log(high) / log(10.0)) - 2.0)
	return Vector3(low, high, step)


## Maps property name to its `##` doc comment, read from the script's source, to use as a tooltip.
static func read_tooltips(script: Script) -> Dictionary:
	var result: Dictionary = {}
	# Walk up the base scripts too, so a stats class that extends another shows the base's tooltips.
	var current: Script = script
	while current != null:
		var source: String = (current as GDScript).source_code if current is GDScript else ""
		var pending: PackedStringArray = PackedStringArray()
		for raw: String in source.split("\n"):
			var line: String = raw.strip_edges()
			if line.begins_with("##"):
				pending.append(line.trim_prefix("##").strip_edges())
			elif line.begins_with("@export") and " var " in line:
				var prop: String = line.split(" var ")[1].split(":")[0].strip_edges()
				if not pending.is_empty() and not result.has(prop):
					result[prop] = " ".join(pending)
				pending.clear()
			else:
				pending.clear()
		current = current.get_base_script()
	return result
