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

## True while the UI scale slider is dragged: the menu rescales only on release, so it doesn't move under the cursor.
var _scale_dragging: bool = false


func _ready() -> void:
	GameSettings.load_and_apply()
	_volume_slider.value = GameSettings.master_volume
	_fullscreen_check.button_pressed = GameSettings.fullscreen
	_volume_slider.value_changed.connect(_on_volume_changed)
	_fullscreen_check.toggled.connect(_on_fullscreen_toggled)
	_ui_scale_slider.value = GameSettings.ui_scale
	_ui_scale_slider.value_changed.connect(_on_ui_scale_changed)
	_ui_scale_slider.drag_started.connect(func() -> void: _scale_dragging = true)
	_ui_scale_slider.drag_ended.connect(_on_ui_scale_drag_ended)
	get_tree().root.size_changed.connect(_show_ui_scale)
	_show_ui_scale()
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


func _on_ui_scale_changed(value: float) -> void:
	_ui_scale_value.text = "%d%%" % roundi(value * 100.0)
	if not _scale_dragging:
		_apply_ui_scale(value)


func _on_ui_scale_drag_ended(_changed: bool) -> void:
	_scale_dragging = false
	_apply_ui_scale(_ui_scale_slider.value)


func _apply_ui_scale(value: float) -> void:
	GameSettings.ui_scale = value
	UiScale.refresh()
	_show_ui_scale()


## The setting as a percentage, or FULL where it already fills the window (the most the UI grows).
func _show_ui_scale() -> void:
	var full: bool = UiScale.fill_share() >= 0.999
	_ui_scale_value.text = "FULL" if full else "%d%%" % roundi(GameSettings.ui_scale * 100.0)
