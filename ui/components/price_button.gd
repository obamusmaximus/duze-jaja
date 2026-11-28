class_name PriceButton
extends Button
## A button that reads like a price list row: the name on the left, the cost right-aligned in figures. The two labels
## follow the button's state by theme variation (light text on the dark normal fill, dark text on the hover and
## pressed fills, concrete when disabled), so the row reads the same as a plain button.

var _name := HudModule.label("", &"LabelCaptionLight")
var _cost := HudModule.label("", &"LabelNumber")
var _mode: int = -1


func _init(item_name: String = "", cost: int = 0) -> void:
	theme_type_variation = &"ButtonRow"
	var row := HBoxContainer.new()
	row.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	row.add_theme_constant_override(&"separation", UiTokens.UNIT * 2)
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_name.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_name.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_cost.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_cost.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(_name)
	row.add_child(_cost)
	add_child(row)
	set_item(item_name, cost)


func set_item(item_name: String, cost: int) -> void:
	_name.text = item_name.to_upper()
	_cost.text = str(cost)
	_fit()


func _ready() -> void:
	theme_changed.connect(_fit)
	_fit()


func _notification(what: int) -> void:
	if what == NOTIFICATION_DRAW:
		_follow_state()


## The button's own minimum size comes from its (empty) text, so take the labels' room plus the style's margins.
func _fit() -> void:
	var style: StyleBox = get_theme_stylebox(&"normal")
	var name_size: Vector2 = _name.get_combined_minimum_size()
	var cost_size: Vector2 = _cost.get_combined_minimum_size()
	var labels := Vector2(name_size.x + UiTokens.UNIT * 2 + cost_size.x, maxf(name_size.y, cost_size.y))
	custom_minimum_size = labels + style.get_minimum_size()
	var row := _name.get_parent() as Control
	row.offset_left = style.get_margin(SIDE_LEFT)
	row.offset_right = -style.get_margin(SIDE_RIGHT)
	row.offset_top = style.get_margin(SIDE_TOP)
	row.offset_bottom = -style.get_margin(SIDE_BOTTOM)


func _follow_state() -> void:
	var mode: int = get_draw_mode()
	if mode == _mode:
		return
	_mode = mode
	match mode:
		DRAW_NORMAL:
			_name.theme_type_variation = &"LabelCaptionLight"
			_cost.theme_type_variation = &"LabelNumber"
		DRAW_DISABLED:
			_name.theme_type_variation = &"LabelDisabled"
			_cost.theme_type_variation = &"LabelDisabled"
		_:
			_name.theme_type_variation = &"LabelCaptionDark"
			_cost.theme_type_variation = &"LabelNumberDark"
