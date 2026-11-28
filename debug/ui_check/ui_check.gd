extends SceneTree
## Debug: checks the controls menu, screen fitting and text contrast. Every Input Map action is listed, the default
## bindings don't clash, rebinding survives a save and reload, the menus stay on screen at a range of sizes, and every
## label variation keeps its contrast on the panels it sits on. Writes only to a
## scratch bindings file. Run after adding an action or a menu:
## godot --headless --path . --script res://debug/ui_check/ui_check.gd

const SCRATCH: String = "user://keybinds_check.cfg"
## Logical screen sizes: the base size, wide, 4:3, and ones far too small for the menus.
const SIZES: Array[Vector2i] = [Vector2i(1920, 1080), Vector2i(2560, 1080), Vector2i(1920, 1440),
		Vector2i(1920, 900), Vector2i(1280, 640), Vector2i(800, 600)]

var _failures: PackedStringArray = []
var _checks: int = 0


func _init() -> void:
	_run()


func _run() -> void:
	await process_frame
	KeyBindings.path = SCRATCH
	DirAccess.remove_absolute(SCRATCH)
	KeyBindings.load_and_apply()
	_check_contrast()
	_check_catalog()
	_check_bindings()
	await _check_menu()
	await _check_fit()
	DirAccess.remove_absolute(SCRATCH)
	for failure: String in _failures:
		print("FAIL  ", failure)
	print("ui check: %d checks, %d failed" % [_checks, _failures.size()])
	quit(1 if _failures.size() > 0 else 0)


func _expect(ok: bool, what: String) -> void:
	_checks += 1
	if not ok:
		_failures.append(what)


func _check_catalog() -> void:
	for property: Dictionary in ProjectSettings.get_property_list():
		var setting: String = property["name"]
		if not setting.begins_with("input/") or setting.begins_with("input/ui_"):
			continue
		var action := StringName(setting.trim_prefix("input/"))
		_expect(KeyCatalog.has(action) or action in KeyCatalog.UNLISTED, "%s has no row in KeyCatalog" % action)
	for action: StringName in KeyCatalog.actions():
		_expect(InputMap.has_action(action), "%s is listed but not in the Input Map" % action)
		_expect(not KeyBindings.is_changed(action), "%s reads as changed at its default" % action)
		for event: InputEvent in KeyBindings.events_of(action):
			_expect(KeyBindings.refusal(action, event) == "", "%s's default breaks its own rule" % action)
			var clashes: Array[StringName] = KeyBindings.conflicts(action, event)
			_expect(clashes.is_empty(), "%s %s clashes with %s" % [action, KeyBindings.event_text(event), clashes])
			var copy: InputEvent = KeyBindings.decode(KeyBindings.encode(event))
			_expect(copy != null and KeyBindings.same_input(copy, event), "%s doesn't survive encoding" % action)


func _check_bindings() -> void:
	var key := InputEventKey.new()
	key.physical_keycode = KEY_K
	key.pressed = true
	var binding: InputEvent = KeyBindings.from_input(key)
	KeyBindings.assign(&"order_stop", 0, binding)
	KeyBindings.save()
	KeyBindings.reset_all()
	_expect(not KeyBindings.is_changed(&"order_stop"), "reset keeps a change")
	KeyBindings.load_and_apply()
	_expect(KeyBindings.short_text(&"order_stop") == "K", "a saved binding isn't loaded")
	var pressed := InputEventKey.new()
	pressed.physical_keycode = KEY_K
	pressed.pressed = true
	_expect(pressed.is_action_pressed(&"order_stop"), "the new key doesn't fire the action")
	pressed.physical_keycode = KEY_S
	_expect(not pressed.is_action_pressed(&"order_stop"), "the old key still fires the action")
	_expect(&"order_stop" in KeyBindings.conflicts(&"order_attack_move", binding), "a clash in one mode is missed")
	_expect(KeyBindings.conflicts(&"air_brake", binding).is_empty(), "a key in another mode counts as a clash")
	KeyBindings.assign(&"order_stop", 1, binding)
	_expect(KeyBindings.events_of(&"order_stop").size() == 1, "one input can fill two slots")
	_expect(KeyBindings.clear(&"order_stop", 0), "an optional action can't be cleared")
	KeyBindings.save()
	KeyBindings.load_and_apply()
	_expect(KeyBindings.events_of(&"order_stop").is_empty(), "a cleared action doesn't stay cleared")
	_expect(not KeyBindings.clear(&"show_keybinds", 0), "a required action can be cleared")
	_expect(KeyBindings.refusal(&"select", binding) != "", "a key is allowed where a mouse button is needed")
	var config := ConfigFile.new()
	config.set_value(KeyBindings.SECTION, "order_stop", ["nonsense"])
	config.set_value(KeyBindings.SECTION, "pause", ["key:p:75"])
	config.set_value(KeyBindings.SECTION, "no_such_action", ["key:p:75"])
	config.save(SCRATCH)
	KeyBindings.load_and_apply()
	_expect(not KeyBindings.is_changed(&"order_stop"), "a broken entry doesn't fall back to the default")
	_expect(not KeyBindings.is_changed(&"pause"), "a locked action loads a change")
	DirAccess.remove_absolute(SCRATCH)
	KeyBindings.load_and_apply()


## Drives the menu with input events, as a player would.
func _check_menu() -> void:
	var page: Node = root.get_node("KeybindPage")
	await _press(KEY_TAB)
	_expect(page.is_open() and paused, "Tab doesn't open the menu and pause")
	await _press(KEY_ESCAPE)
	_expect(not page.is_open() and not paused, "Esc doesn't close the menu and unpause")
	paused = true
	page.open()
	page.close()
	_expect(paused, "closing the menu unpauses a game that was already paused")
	paused = false
	page.open()
	page._on_slot_pressed(&"order_stop", 0)
	await _press(KEY_ESCAPE)
	_expect(page.is_open() and not KeyBindings.is_changed(&"order_stop"), "Esc doesn't cancel a capture")
	page._on_slot_pressed(&"order_stop", 0)
	await _press(KEY_TAB)
	_expect(page.is_open() and KeyBindings.refusal(&"order_stop", KeyBindings.events_of(&"show_keybinds")[0]) == ""
			and KeyBindings.short_text(&"order_stop") == "S", "a reserved clash is bound without asking")
	page._stop_editing()
	page._on_slot_pressed(&"order_stop", 0)
	await _press(KEY_A)
	_expect(KeyBindings.short_text(&"order_stop") == "S", "a clashing key is taken without asking")
	page._replace.pressed.emit()
	_expect(KeyBindings.short_text(&"order_stop") == "A" and KeyBindings.events_of(&"order_attack_move").is_empty(),
			"Replace doesn't move the key")
	page._on_slot_pressed(&"select", 0)
	var click := InputEventMouseButton.new()
	click.button_index = MOUSE_BUTTON_XBUTTON1
	click.pressed = true
	root.push_input(click)
	_expect(KeyBindings.short_text(&"select") == "MOUSE 4", "a mouse button isn't captured")
	page._on_reset_all_pressed()
	_expect(KeyBindings.is_changed(&"select"), "Reset all doesn't ask first")
	page._on_reset_all_pressed()
	_expect(not KeyBindings.is_changed(&"select"), "Reset all doesn't reset")
	page.close()


func _press(code: Key) -> void:
	var event := InputEventKey.new()
	event.physical_keycode = code
	event.keycode = code
	event.pressed = true
	root.push_input(event)
	await process_frame


func _check_fit() -> void:
	root.content_scale_mode = Window.CONTENT_SCALE_MODE_DISABLED
	var page: Node = root.get_node("KeybindPage")
	page.open()
	var menu: Node = (load("res://menus/pause_menu.tscn") as PackedScene).instantiate()
	root.add_child(menu)
	menu.visible = true
	var hud_stats: UiStats = load("res://tuning/ui_default.tres")
	var loading := LoadingScreen.new()
	root.add_child(loading)
	var stages: Array[Array] = []
	for i: int in 8:
		stages.append([StringName("s%d" % i), "Stage %d" % i])
	loading.setup(hud_stats, "Fit check", stages)
	for screen: Vector2i in SIZES:
		root.size = screen
		for i: int in 6:
			await process_frame
		for fit: Node in root.find_children("*", "Container", true, false):
			if fit is ScreenFit and (fit as Control).is_visible_in_tree():
				_check_inside(fit as ScreenFit, Vector2(screen))
	page.close()


func _check_inside(fit: ScreenFit, screen: Vector2) -> void:
	for child: Node in fit.get_children():
		var panel := child as Control
		if panel == null or not panel.visible:
			continue
		var rect: Rect2 = panel.get_global_rect()
		_expect(Rect2(Vector2.ZERO, screen).grow(1.0).encloses(rect),
				"%s under %s leaves a %s screen: %s" % [panel.name, fit.get_parent().name, screen, rect])
		if screen.x >= 1920.0 and screen.y >= 1080.0:
			_expect(is_equal_approx(panel.scale.x, 1.0), "%s is scaled down on a %s screen" % [panel.name, screen])


## Text contrast (WCAG ratios, as the Xbox Accessibility Guidelines use them, XAG 102): 4.5:1 for text, 3:1 for large
## text (36 px and up at 1080p on PC) and disabled text. See-through panels are measured where they are weakest, over
## the brightest ground the map can show.
func _check_contrast() -> void:
	var theme: Theme = load("res://ui/theme/game_theme.tres")
	var bright_ground: Color = UiTokens.OFF_WHITE
	var dark_panels: Array[Color] = [_over(UiTokens.glass(UiTokens.GRAPHITE), bright_ground),
			_over(UiTokens.glass(UiTokens.BLACK), bright_ground), UiTokens.GRAPHITE, UiTokens.BLACK]
	var light_panels: Array[Color] = [UiTokens.BONE, UiTokens.OFF_WHITE, UiTokens.GREEN]
	for variation: StringName in [&"LabelCaption", &"LabelCaptionLight", &"LabelMuted", &"LabelSection", &"LabelHint",
			&"LabelNote", &"LabelNumber", &"LabelHeading", &"LabelTitle", &"LabelDisplay", &"LabelWarning"]:
		_expect_contrast(theme.get_color(&"font_color", variation), dark_panels, _needed(theme, variation), variation)
	for variation: StringName in [&"LabelCaptionDark", &"LabelDark", &"LabelNumberDark", &"LabelHeadingDark"]:
		_expect_contrast(theme.get_color(&"font_color", variation), light_panels, _needed(theme, variation), variation)
	_expect_contrast(theme.get_color(&"font_disabled_color", &"Button"), [UiTokens.BLACK, UiTokens.HATCH], 3.0, &"disabled")


## Large text at the 1920x1080 base size (XAG 102, PC) needs 3:1, the rest 4.5:1.
static func _needed(theme: Theme, variation: StringName) -> float:
	return 3.0 if theme.get_font_size(&"font_size", variation) >= 36 else 4.5


func _expect_contrast(text: Color, backgrounds: Array[Color], needed: float, what: StringName) -> void:
	for background: Color in backgrounds:
		var ratio: float = _ratio(text, background)
		_expect(ratio >= needed, "contrast %s on #%s: %.2f, needs %.1f" % [what, background.to_html(false), ratio, needed])


## A see-through fill over a background (the HUD blends in sRGB).
static func _over(fill: Color, background: Color) -> Color:
	return Color(background.lerp(fill, fill.a), 1.0)


static func _ratio(a: Color, b: Color) -> float:
	var la: float = _luminance(a)
	var lb: float = _luminance(b)
	return (maxf(la, lb) + 0.05) / (minf(la, lb) + 0.05)


static func _luminance(color: Color) -> float:
	var linear: Color = color.srgb_to_linear()
	return 0.2126 * linear.r + 0.7152 * linear.g + 0.0722 * linear.b
