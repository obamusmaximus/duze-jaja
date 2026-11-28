class_name FitScroll
extends ScrollContainer
## A vertical scroll that is as tall as it would like to be while the screen has room, and shrinks and scrolls when
## it doesn't. Use it for any list inside a `ScreenFit` panel that can grow. Give it one child (the content). Outside
## a `ScreenFit` it stays at its minimum height, unless `cap_units` is set (a HUD module's list): then it takes its
## content's height up to that and scrolls past it.

## The height it asks for, in base units. 0: its content's height. Set it where the panel shouldn't change size when
## the content changes (pages behind tabs).
var preferred_units: int = 0:
	set(value):
		preferred_units = value
		_refit()
## It never shrinks below this, in base units; past that the whole panel is scaled down.
var least_units: int = 12
## Outside a `ScreenFit`: the most height it takes, in base units (0: stay at the minimum height).
var cap_units: int = 0:
	set(value):
		cap_units = value
		_refit()

var _content: Control


func _init() -> void:
	horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	follow_focus = true
	child_entered_tree.connect(_on_child_entered)


func wanted_height() -> float:
	if preferred_units > 0:
		return UiTokens.px(preferred_units)
	return _content.get_combined_minimum_size().y if _content != null else 0.0


## Called by `ScreenFit` as it fits the panel.
func set_height(height: float) -> void:
	custom_minimum_size.y = floorf(height)


func _on_child_entered(node: Node) -> void:
	var control := node as Control
	if control == null or control is ScrollBar:
		return
	_content = control
	_content.minimum_size_changed.connect(_refit)
	_refit()


## A scroll's own minimum doesn't follow its content, so the `ScreenFit` above is told to fit again.
func _refit() -> void:
	var node: Node = get_parent()
	while node != null:
		if node is ScreenFit:
			(node as ScreenFit).queue_sort()
			return
		node = node.get_parent()
	if cap_units > 0 and _content != null:
		custom_minimum_size.y = minf(_content.get_combined_minimum_size().y, UiTokens.px(cap_units))
