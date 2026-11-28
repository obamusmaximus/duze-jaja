class_name PressFlash
extends RefCounted
## The HUD's click confirmation: a pressed button flashes acid green and fades linearly (`UiStats`, "Feedback"), so a
## click too quick for the pressed state to show still reads as landed. Runs on real time, paused or slowed.

const META: StringName = &"press_flash"


## Gives `button` the flash once (a second call does nothing).
static func attach(button: BaseButton, stats: UiStats) -> void:
	if button.has_meta(META):
		return
	button.set_meta(META, true)
	button.pressed.connect(_flash.bind(button, stats))


## Gives every button under `root` the flash.
static func attach_all(root: Node, stats: UiStats) -> void:
	for node: Node in root.find_children("*", "BaseButton", true, false):
		attach(node as BaseButton, stats)


static func _flash(button: BaseButton, stats: UiStats) -> void:
	if stats.press_flash_time <= 0.0 or not button.is_inside_tree():
		return
	var cover := ColorRect.new()
	cover.color = Color(UiTokens.GREEN, stats.press_flash_strength)
	cover.mouse_filter = Control.MOUSE_FILTER_IGNORE
	cover.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	button.add_child(cover)
	var tween: Tween = cover.create_tween()
	tween.set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	tween.set_ignore_time_scale(true)
	tween.tween_property(cover, "color:a", 0.0, stats.press_flash_time)
	tween.tween_callback(cover.queue_free)
