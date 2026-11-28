class_name TuningRow
extends PanelContainer
## Debug: one setting in the tuning panel: a star (favourite), its name, and an editor for its type (slider and
## number box for floats and ints, a checkbox, a colour button, a box per component or element). Edits write straight
## into the resource and call `emit_changed()`; every row follows the resource's `changed`, so the same setting shown
## on two pages (a tab, Favourites, a search) stays in step, and Reset shows the saved values. A key setting
## (`TuningCatalog.key_settings`) is highlighted.

## Row columns share the row by stretch ratio, so a long label never pushes the slider. Widths are minimums only.
const LABEL_RATIO: float = 4.0
const EDITOR_RATIO: float = 6.0
const SLIDER_RATIO: float = 2.0
const NUMBER_RATIO: float = 1.0
const NUMBER_MIN_WIDTH: float = 112.0
const SLIDER_MIN_WIDTH: float = 96.0
const ARRAY_BOX_MIN_WIDTH: float = 88.0
const STAR_ON: String = "★"
const STAR_OFF: String = "☆"

var resource: Resource
var prop: StringName
var description: String = ""

var _key: bool = false
var _favourites: TuningFavourites
var _star: Button
## Puts the value into the editor without emitting (the resource changed elsewhere).
var _show: Callable
## The page's hovered row, shared by its rows (one entry), so only one is marked.
var _active: Array[Control]


## A row for `info` (a property dictionary) of `resource`, or null for a type with no editor. `on_hover(row)` runs
## when the row is hovered or its editor focused.
static func make(target: Resource, info: Dictionary, tooltip: String, key: bool, favourites: TuningFavourites,
		on_hover: Callable, active: Array[Control]) -> TuningRow:
	var row := TuningRow.new()
	row.resource = target
	row.prop = StringName(info["name"])
	row.description = tooltip
	row._key = key
	row._favourites = favourites
	row._active = active
	var editor: Control = row._editor(info)
	if editor == null:
		row.free()
		return null
	row._lay_out(editor, on_hover)
	return row


func _enter_tree() -> void:
	resource.changed.connect(_on_changed)
	_favourites.changed.connect(_show_star)
	_on_changed() # Edited elsewhere while this row was out of the tree.
	_show_star()


func _exit_tree() -> void:
	_favourites.changed.disconnect(_show_star)
	resource.changed.disconnect(_on_changed)


## Marks this row as the one in the preview and clears the mark on the page's previous one.
func mark_active() -> void:
	if not _active.is_empty() and is_instance_valid(_active[0]):
		(_active[0] as TuningRow).unmark()
	_active.clear()
	_active.append(self)
	theme_type_variation = &"TuningRowActive"


func unmark() -> void:
	theme_type_variation = &"TuningRowKey" if _key else &"TuningRow"


func _lay_out(editor: Control, on_hover: Callable) -> void:
	unmark()
	custom_minimum_size.y = UiTokens.px(UiTokens.TOOL_ROW_UNITS)
	tooltip_text = description
	var cells := HBoxContainer.new()
	cells.theme_type_variation = &"TuningGapH"
	add_child(cells)
	_star = Button.new()
	_star.theme_type_variation = &"TuningStar"
	_star.focus_mode = Control.FOCUS_NONE
	_star.tooltip_text = "Favourite: show it on the Favourites tab"
	_star.pressed.connect(func() -> void: _favourites.toggle(resource, prop))
	_show_star()
	cells.add_child(_star)
	var label := Label.new()
	label.text = String(prop).capitalize()
	label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	label.size_flags_vertical = Control.SIZE_FILL
	label.size_flags_stretch_ratio = LABEL_RATIO
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	label.clip_text = true
	label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	label.mouse_filter = Control.MOUSE_FILTER_PASS
	label.tooltip_text = description
	cells.add_child(label)
	var cell: Control = editor
	if editor is Button: # A checkbox or colour swatch keeps its own size at the left of the editor column.
		cell = HBoxContainer.new()
		cell.add_child(editor)
		editor.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	cell.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	cell.size_flags_stretch_ratio = EDITOR_RATIO
	cells.add_child(cell)
	if on_hover.is_valid():
		mouse_filter = Control.MOUSE_FILTER_PASS
		var hovered: Callable = func() -> void:
			mark_active()
			on_hover.call(self)
		mouse_entered.connect(hovered)
		_on_focus(editor, hovered)


func _show_star() -> void:
	var on: bool = _favourites.has(resource, prop)
	_star.text = STAR_ON if on else STAR_OFF
	_star.modulate = UiTokens.GREEN if on else UiTokens.CONCRETE


func _on_changed() -> void:
	if _show.is_valid():
		_show.call(resource.get(prop))


## Calls `hovered` when `control` or any control inside it takes focus.
static func _on_focus(control: Control, hovered: Callable) -> void:
	if control.focus_mode != Control.FOCUS_NONE:
		control.focus_entered.connect(hovered)
	for child: Node in control.get_children(true):
		if child is Control:
			_on_focus(child as Control, hovered)


func _editor(info: Dictionary) -> Control:
	var value: Variant = resource.get(prop)
	match typeof(value):
		TYPE_FLOAT, TYPE_INT:
			return _number_editor(info, value)
		TYPE_BOOL:
			var check := CheckBox.new()
			check.button_pressed = value
			check.toggled.connect(func(on: bool) -> void: _apply(on))
			_show = func(v: Variant) -> void: check.set_pressed_no_signal(v)
			return check
		TYPE_COLOR:
			var picker := ColorPickerButton.new()
			picker.custom_minimum_size = Vector2(70.0, 24.0)
			picker.color = value
			picker.color_changed.connect(func(color: Color) -> void: _apply(color))
			_show = func(v: Variant) -> void: picker.color = v
			return picker
		TYPE_PACKED_FLOAT32_ARRAY:
			return _boxes_editor(value.size(), ARRAY_BOX_MIN_WIDTH, func(i: int, v: float) -> void:
				var items := PackedFloat32Array(resource.get(prop))
				items[i] = v
				_apply(items))
		TYPE_VECTOR2, TYPE_VECTOR3:
			return _boxes_editor(2 if value is Vector2 else 3, 0.0, func(i: int, v: float) -> void:
				var current: Variant = resource.get(prop)
				current[i] = v
				_apply(current))
	return null


func _number_editor(info: Dictionary, value: float) -> Control:
	var is_int: bool = typeof(value) == TYPE_INT
	var bounds: Vector3 = TuningFields.slider_range(String(prop), info, value, is_int)
	var slider := HSlider.new()
	slider.min_value = bounds.x
	slider.max_value = bounds.y
	slider.step = bounds.z
	slider.allow_greater = true
	slider.allow_lesser = true
	slider.custom_minimum_size.x = SLIDER_MIN_WIDTH
	slider.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	slider.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	slider.size_flags_stretch_ratio = SLIDER_RATIO
	slider.value = value
	var spin := _spin(1.0 if is_int else maxf(bounds.z * 0.1, 0.00001))
	spin.custom_arrow_step = bounds.z
	spin.custom_minimum_size.x = NUMBER_MIN_WIDTH
	spin.size_flags_stretch_ratio = NUMBER_RATIO
	spin.value = value
	slider.value_changed.connect(func(v: float) -> void:
		spin.set_value_no_signal(v)
		_apply(int(roundf(v)) if is_int else v))
	spin.value_changed.connect(func(v: float) -> void:
		slider.set_value_no_signal(v)
		_apply(int(roundf(v)) if is_int else v))
	_show = func(v: Variant) -> void:
		slider.set_value_no_signal(v)
		spin.set_value_no_signal(v)
	var box := HBoxContainer.new()
	box.theme_type_variation = &"TuningGapH"
	box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	box.add_child(slider)
	box.add_child(spin)
	return box


## One number box per component or element; `write(index, value)` stores an edit.
func _boxes_editor(count: int, min_width: float, write: Callable) -> Control:
	var box := HBoxContainer.new()
	box.theme_type_variation = &"TuningTightH"
	var spins: Array[SpinBox] = []
	var value: Variant = resource.get(prop)
	for i: int in count:
		var spin := _spin(0.1)
		spin.custom_minimum_size.x = min_width
		spin.value = value[i]
		spin.value_changed.connect(func(v: float) -> void: write.call(i, v))
		box.add_child(spin)
		spins.append(spin)
	_show = func(v: Variant) -> void:
		var count_shown: int = mini(spins.size(), v.size()) if v is PackedFloat32Array else spins.size()
		for i: int in count_shown:
			spins[i].set_value_no_signal(v[i])
	return box


static func _spin(step: float) -> SpinBox:
	var spin := SpinBox.new()
	spin.allow_greater = true
	spin.allow_lesser = true
	spin.min_value = -1.0e9
	spin.max_value = 1.0e9
	spin.step = step
	spin.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	spin.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	spin.get_line_edit().alignment = HORIZONTAL_ALIGNMENT_RIGHT
	return spin


func _apply(value: Variant) -> void:
	if value is float:
		value = snappedf(value, 0.000001) # Sliders work in 32-bit steps; keep the stored value clean.
	resource.set(prop, value)
	resource.emit_changed()
