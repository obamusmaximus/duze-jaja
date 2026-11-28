class_name PauseMenu
extends CanvasLayer
## Pause menu: ESC pauses the game and offers Resume, a match trial (`TrialButton`), Options (volume, UI scale, fullscreen), Controls (the
## `KeybindPage`), the debug Tuning panel, terrain edit
## and test units buttons (debug builds only) and Quit. ESC again goes back, or resumes. It keeps running while the tree is paused (process mode
## "always"). Every level instances one.

@onready var _main_panel: Control = %MainPanel
@onready var _options_panel: Control = %OptionsPanel
@onready var _resume_button: Button = %ResumeButton
@onready var _options_button: Button = %OptionsButton
@onready var _controls_button: Button = %ControlsButton
@onready var _quit_button: Button = %QuitButton
@onready var _tuning_button: Button = %TuningButton
@onready var _test_units_button: TestUnitsButton = %TestUnitsButton
@onready var _trial_button: TrialButton = %TrialButton
@onready var _terrain_edit_button: TerrainEditButton = %TerrainEditButton
@onready var _tuning_panel: TuningPanel = %TuningPanel
@onready var _back_button: Button = %BackButton
@onready var _volume_slider: HSlider = %VolumeSlider
@onready var _fullscreen_check: CheckButton = %FullscreenCheck
@onready var _ui_scale_slider: HSlider = %UiScaleSlider
@onready var _ui_scale_value: Label = %UiScaleValue

## True while the UI scale slider is held: the menu rescales only on release, so it doesn't move under the cursor.
var _scale_dragging: bool = false
## The lowest UI scale setting the slider offers; its top is `UiScale.full_setting()`, the most that still grows.
const UI_SCALE_MIN: float = 0.5


func _ready() -> void:
	GameSettings.load_and_apply()
	_volume_slider.value = GameSettings.master_volume
	_fullscreen_check.button_pressed = GameSettings.fullscreen
	_volume_slider.value_changed.connect(_on_volume_changed)
	_fullscreen_check.toggled.connect(_on_fullscreen_toggled)
	_fit_ui_scale_range()
	_ui_scale_slider.value_changed.connect(_on_ui_scale_changed)
	_ui_scale_slider.drag_started.connect(func() -> void: _scale_dragging = true)
	_ui_scale_slider.drag_ended.connect(_on_ui_scale_drag_ended)
	get_tree().root.size_changed.connect(_fit_ui_scale_range)
	_resume_button.pressed.connect(resume)
	_options_button.pressed.connect(_show_options.bind(true))
	_back_button.pressed.connect(_show_options.bind(false))
	_controls_button.pressed.connect(KeybindPage.open)
	KeybindPage.closed.connect(_on_controls_closed)
	_quit_button.pressed.connect(get_tree().quit)
	_tuning_button.visible = OS.is_debug_build()
	_tuning_button.pressed.connect(_show_tuning.bind(true))
	_tuning_panel.back_pressed.connect(_show_tuning.bind(false))
	visible = false


func _unhandled_input(event: InputEvent) -> void:
	if not event.is_action_pressed(&"pause"):
		return
	get_viewport().set_input_as_handled()
	if not get_tree().paused:
		pause()
	elif _options_panel.visible:
		_show_options(false)
	elif _tuning_panel.visible:
		_show_tuning(false)
	else:
		resume()


func pause() -> void:
	get_tree().paused = true
	visible = true
	_test_units_button.refresh()
	_trial_button.refresh()
	_terrain_edit_button.refresh()
	_tuning_panel.visible = false
	_show_options(false)


func resume() -> void:
	GameSettings.save()
	get_tree().paused = false
	visible = false


func _show_options(show_options: bool) -> void:
	_options_panel.visible = show_options
	_main_panel.visible = not show_options
	if show_options:
		_volume_slider.grab_focus()
	else:
		GameSettings.save()
		_resume_button.grab_focus()


func _show_tuning(show_tuning: bool) -> void:
	_tuning_panel.visible = show_tuning
	_main_panel.visible = not show_tuning
	if show_tuning:
		_tuning_panel.open()
	else:
		_tuning_button.grab_focus()


func _on_controls_closed() -> void:
	if visible and _main_panel.visible:
		_controls_button.grab_focus()


func _on_volume_changed(value: float) -> void:
	GameSettings.master_volume = value
	GameSettings.apply()


func _on_fullscreen_toggled(pressed: bool) -> void:
	GameSettings.fullscreen = pressed
	GameSettings.apply()


## A mouse press on the track sets the value before the drag starts, so a press counts as a drag too: only keys
## apply at once.
func _on_ui_scale_changed(value: float) -> void:
	_ui_scale_value.text = _scale_text(value)
	if not _scale_dragging and not Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT):
		_apply_ui_scale(value, false)


func _on_ui_scale_drag_ended(_changed: bool) -> void:
	_scale_dragging = false
	_apply_ui_scale(_ui_scale_slider.value, true)


## Rescales the UI; with `keep_cursor`, the cursor follows the slider's knob to where the rescaled menu put it.
func _apply_ui_scale(value: float, keep_cursor: bool) -> void:
	GameSettings.ui_scale = value
	UiScale.refresh()
	_ui_scale_value.text = _scale_text(value)
	if not keep_cursor:
		return
	await get_tree().process_frame # The menu lays out at the new scale.
	var rect: Rect2 = _ui_scale_slider.get_global_rect()
	var knob := Vector2(rect.position.x + rect.size.x * _ui_scale_slider.get_as_ratio(), rect.get_center().y)
	Input.warp_mouse(get_viewport().get_final_transform() * knob)


## The slider spans from `UI_SCALE_MIN` to the most that still grows on this window; the setting is kept as it is
## (a bigger window may allow more), only shown at the top when it's beyond.
func _fit_ui_scale_range() -> void:
	var full: float = maxf(UiScale.full_setting(), UI_SCALE_MIN + 0.05)
	_ui_scale_slider.set_value_no_signal(UI_SCALE_MIN)
	_ui_scale_slider.min_value = UI_SCALE_MIN
	_ui_scale_slider.max_value = full
	_ui_scale_slider.set_value_no_signal(minf(GameSettings.ui_scale, full))
	_ui_scale_value.text = _scale_text(_ui_scale_slider.value)


## The setting as a percentage, or FULL at the top of the slider (the most the UI grows on this window).
func _scale_text(value: float) -> String:
	return "FULL" if value >= _ui_scale_slider.max_value - 0.001 else "%d%%" % roundi(value * 100.0)
