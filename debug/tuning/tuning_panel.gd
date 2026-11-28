class_name TuningPanel
extends PanelContainer
## Debug: the panel (opened from the pause menu) for tuning the game while testing it. Tabs follow the parts of the
## game (`TuningCatalog.TABS`); each resource is a folded entry (`TuningEntry`) whose key settings come first. Starred
## settings gather on the Favourites tab; the search box finds settings (and entries, by name) across every tab.
## Values change live; Save writes the resources of the page showing back to their .tres files, Reset reloads them
## from disk. The preview column (TuningPreview) shows a diagram and the description of the setting last hovered.

## Emitted when Back is pressed. The pause menu closes this panel.
signal back_pressed

## Share of the viewport the panel takes, and the width below which the preview column is dropped.
const SCREEN_SHARE: Vector2 = Vector2(0.9, 0.88)
const PREVIEW_MIN_PANEL_WIDTH: float = 1100.0
## A search needs this many characters, and shows at most this many settings.
const SEARCH_MIN_CHARS: int = 2
const SEARCH_LIMIT: int = 80

var _built: bool = false
var _catalog: TuningCatalog
var _favourites := TuningFavourites.new()
## Every entry: {resource, name, heading, tab}, in tab order.
var _index: Array[Dictionary] = []
var _search := LineEdit.new()
var _results: ScrollContainer
var _favourites_page: ScrollContainer

@onready var _tabs: TabContainer = %Tabs
@onready var _preview: TuningPreview = %Preview
@onready var _status: Label = %Status
@onready var _save_button: Button = %SaveButton
@onready var _reset_button: Button = %ResetButton
@onready var _back_button: Button = %BackButton


func _ready() -> void:
	_save_button.pressed.connect(_on_save_pressed)
	_reset_button.pressed.connect(_on_reset_pressed)
	_back_button.pressed.connect(back_pressed.emit)
	_save_button.text = "SAVE PAGE TO .TRES"
	_reset_button.text = "RESET PAGE"
	get_viewport().size_changed.connect(func() -> void:
		if visible:
			fit_to_screen())
	_search.placeholder_text = "Search settings and entries (speed, tank, fog...)"
	_search.clear_button_enabled = true
	_search.text_changed.connect(_on_search)
	var column: Node = _tabs.get_parent().get_parent()
	column.add_child(_search)
	column.move_child(_search, 1)
	_results = _page("Search")
	_results.visible = false
	_results.size_flags_stretch_ratio = _tabs.size_flags_stretch_ratio
	_tabs.get_parent().add_child(_results)
	_tabs.get_parent().move_child(_results, 0)


## Shows the panel, building the tabs the first time.
func open() -> void:
	if not _built:
		_build()
	fit_to_screen()
	_status.text = ""
	visible = true
	_back_button.grab_focus()


## Sizes the panel to a share of the screen, allowing for the menu scale. The tabs take whatever height is left.
func fit_to_screen() -> void:
	var menu_scale: Vector2 = get_global_transform().get_scale().max(Vector2(0.01, 0.01))
	var room: Vector2 = get_viewport_rect().size / menu_scale
	custom_minimum_size = (room * SCREEN_SHARE).floor()
	_preview.visible = custom_minimum_size.x >= PREVIEW_MIN_PANEL_WIDTH # Too narrow: the rows need the room.


func _build() -> void:
	_built = true
	_catalog = TuningCatalog.new()
	_favourites_page = _page("★ Favourites")
	_tabs.add_child(_favourites_page)
	for tab: Array in TuningCatalog.TABS:
		var page: ScrollContainer = _page(tab[0])
		_tabs.add_child(page)
		var column: VBoxContainer = page.get_child(0)
		var shown: Array[Resource] = []
		for section: Array in tab[1]:
			var resources: Array[Resource] = _catalog.resources_of(section[1])
			if resources.is_empty():
				continue
			var heading: String = section[0]
			if resources.size() > 1:
				column.add_child(_label(heading.to_upper(), &"TuningSectionLabel"))
			for resource: Resource in resources:
				var entry_name: String = heading.to_upper() if resources.size() == 1 \
						else TuningCatalog.entry_name(resource, resources)
				column.add_child(_entry(resource, entry_name))
				_index.append({"resource": resource, "name": entry_name, "heading": heading, "tab": tab[0]})
				shown.append(resource)
		page.set_meta("resources", shown)
	for i: int in _tabs.get_tab_count():
		_tabs.set_tab_title(i, (_tabs.get_child(i) as Node).name.to_upper())
	_fill_favourites()
	_favourites.changed.connect(_fill_favourites, CONNECT_DEFERRED) # Deferred: the star pressed may be on this page.
	_tabs.current_tab = 1 if _favourites.items().is_empty() else 0


func _page(page_name: String) -> ScrollContainer:
	var scroll := ScrollContainer.new()
	scroll.name = page_name
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	var column := VBoxContainer.new()
	column.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	column.theme_type_variation = &"TuningGapV"
	scroll.add_child(column)
	return scroll


func _entry(resource: Resource, entry_name: String) -> TuningEntry:
	var entry := TuningEntry.new()
	entry.setup(resource, entry_name, _favourites, _on_hover)
	return entry


func _label(text: String, variation: StringName) -> Label:
	var label := Label.new()
	label.text = text
	label.theme_type_variation = variation
	return label


func _on_hover(row: TuningRow) -> void:
	_preview.show_for(row.resource, row.prop, row.description)


## The starred settings, grouped under their entry, in the order they were starred.
func _fill_favourites() -> void:
	var column: VBoxContainer = _clear(_favourites_page)
	var order: Array[String] = []
	var props: Dictionary = {}
	for item: PackedStringArray in _favourites.items():
		if not props.has(item[0]):
			order.append(item[0])
			var list: Array[StringName] = []
			props[item[0]] = list
		(props[item[0]] as Array[StringName]).append(StringName(item[1]))
	var shown: Array[Resource] = []
	var active: Array[Control] = []
	for path: String in order:
		var found: Dictionary = _entry_of(path)
		if found.is_empty():
			continue
		column.add_child(_label("%s  ·  %s" % [found["name"], (found["heading"] as String).to_upper()],
				&"TuningSectionLabel"))
		for row: TuningRow in TuningFields.rows_for(found["resource"], props[path], _favourites, _on_hover, active):
			column.add_child(row)
		shown.append(found["resource"])
	if shown.is_empty():
		column.add_child(_label("Star a setting (☆ at the start of its row) to keep it here.", &"TuningMuted"))
	_favourites_page.set_meta("resources", shown)


func _entry_of(path: String) -> Dictionary:
	for item: Dictionary in _index:
		if (item["resource"] as Resource).resource_path == path:
			return item
	return {}


## Entries whose name or section matches (to open), then settings whose name matches, under their entry.
func _on_search(text: String) -> void:
	var query: String = text.strip_edges().to_lower()
	var searching: bool = query.length() >= SEARCH_MIN_CHARS
	_results.visible = searching
	_tabs.visible = not searching
	if not searching:
		return
	var column: VBoxContainer = _clear(_results)
	var shown: Array[Resource] = []
	for item: Dictionary in _index:
		if query in (item["name"] as String).to_lower() or query in (item["heading"] as String).to_lower():
			column.add_child(_entry(item["resource"], "%s  ·  %s" % [item["name"], (item["tab"] as String).to_upper()]))
			shown.append(item["resource"])
	var count: int = 0
	var active: Array[Control] = []
	for item: Dictionary in _index:
		var resource: Resource = item["resource"]
		var matches: Array[StringName] = []
		for info: Dictionary in TuningFields.get_editable_properties(resource):
			var prop: String = info["name"]
			if query in prop.to_lower() or query in prop.capitalize().to_lower():
				matches.append(StringName(prop))
		var rows: Array[TuningRow] = TuningFields.rows_for(resource, matches, _favourites, _on_hover, active)
		if rows.is_empty():
			continue
		column.add_child(_label("%s  ·  %s" % [item["name"], (item["heading"] as String).to_upper()],
				&"TuningSectionLabel"))
		for row: TuningRow in rows:
			column.add_child(row)
		if not shown.has(resource):
			shown.append(resource)
		count += rows.size()
		if count >= SEARCH_LIMIT:
			column.add_child(_label("More match: search for something narrower.", &"TuningMuted"))
			break
	if column.get_child_count() == 0:
		column.add_child(_label("Nothing matches.", &"TuningMuted"))
	_results.set_meta("resources", shown)


## Empties a page and returns its column.
func _clear(page: ScrollContainer) -> VBoxContainer:
	var column: VBoxContainer = page.get_child(0)
	for child: Node in column.get_children():
		column.remove_child(child)
		child.queue_free()
	return column


func _current_page() -> ScrollContainer:
	return _results if _results.visible else _tabs.get_current_tab_control() as ScrollContainer


func _current_resources() -> Array[Resource]:
	var items: Array[Resource] = []
	items.assign(_current_page().get_meta("resources", []))
	return items


func _on_save_pressed() -> void:
	var saved: PackedStringArray = PackedStringArray()
	for resource: Resource in _current_resources():
		var error: int = ResourceSaver.save(resource, resource.resource_path)
		if error != OK:
			_status.text = "Could not save %s (error %d)" % [resource.resource_path.get_file(), error]
			return
		saved.append(resource.resource_path.get_file())
	_status.text = "Saved " + ", ".join(saved) if not saved.is_empty() else "Nothing on this page to save"


## The rows follow their resources, so they show the saved values at once.
func _on_reset_pressed() -> void:
	for resource: Resource in _current_resources():
		var fresh: Resource = ResourceLoader.load(resource.resource_path, "", ResourceLoader.CACHE_MODE_IGNORE)
		if fresh != null:
			TuningFields.copy_values(fresh, resource)
	_preview.clear()
	_status.text = "Reset to the saved values"
