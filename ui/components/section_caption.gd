class_name SectionCaption
extends HBoxContainer
## A section head inside a module: a widely spaced upper-case caption with a thin rule running on to the right edge,
## so a module's parts read as sections rather than as one more row of buttons.


func _init(text: String = "") -> void:
	add_theme_constant_override(&"separation", UiTokens.UNIT)
	var caption := HudModule.label(text.to_upper(), &"LabelSection")
	add_child(caption)
	var rule := ColorRect.new()
	rule.color = UiTokens.RULE
	rule.custom_minimum_size.y = UiTokens.BORDER
	rule.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	rule.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	rule.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(rule)
