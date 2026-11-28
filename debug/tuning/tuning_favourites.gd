class_name TuningFavourites
extends RefCounted
## Debug: the settings starred in the tuning panel, kept per machine in `user://tuning_favourites.cfg` as
## "res://tuning/x.tres::property" in the order they were starred.

signal changed

const PATH: String = "user://tuning_favourites.cfg"

var _items: PackedStringArray = PackedStringArray()


func _init() -> void:
	var config := ConfigFile.new()
	if config.load(PATH) == OK:
		_items = PackedStringArray(config.get_value("favourites", "items", PackedStringArray()))


static func key_of(resource: Resource, prop: StringName) -> String:
	return "%s::%s" % [resource.resource_path, prop]


func has(resource: Resource, prop: StringName) -> bool:
	return _items.has(key_of(resource, prop))


func toggle(resource: Resource, prop: StringName) -> void:
	var key: String = key_of(resource, prop)
	if _items.has(key):
		_items.remove_at(_items.find(key))
	else:
		_items.append(key)
	var config := ConfigFile.new()
	config.set_value("favourites", "items", _items)
	config.save(PATH)
	changed.emit()


## [resource path, property] pairs, in the order they were starred.
func items() -> Array[PackedStringArray]:
	var out: Array[PackedStringArray] = []
	for item: String in _items:
		out.append(item.split("::"))
	return out
