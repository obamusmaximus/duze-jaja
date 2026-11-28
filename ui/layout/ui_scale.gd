extends Node
## Autoload (`UiScale`): sets how big the whole 2D UI draws (HUDs, helmet HUD, menus, overlays) through the root
## window's `content_scale_factor`. The project stretch alone fills any window as if it were 1920x1080, so a big or
## dense screen draws the UI huge. Instead one UI pixel draws at `UiStats.points_per_px` OS points times the player's
## `GameSettings.ui_scale`, so the UI keeps about the same physical size and a bigger screen shows more map. It never
## draws bigger than the stretch would (the logical screen stays at least 1920x1080, which the layouts need).
## Everything 2D shares the one factor, so every view and menu stays at the same scale (`docs/mechanics/ui.md`).

const STATS_PATH: String = "res://tuning/ui_default.tres"

var _stats: UiStats


func _ready() -> void:
	GameSettings.load_and_apply()
	_stats = load(STATS_PATH) as UiStats
	_stats.changed.connect(refresh)
	get_tree().root.size_changed.connect(refresh)
	refresh()


func _exit_tree() -> void:
	_stats = null


## Re-applies the scale after the window, the setting or the tuning changed.
func refresh() -> void:
	var root: Window = get_tree().root
	var factor: float = fill_share()
	if not is_equal_approx(root.content_scale_factor, factor):
		root.content_scale_factor = factor


## The share of the stretch's own scale that draws one UI pixel at `points` OS points (`os` window pixels per point)
## in a `window` (pixels) whose stretch base is `base`. Never above 1: the UI never outgrows the stretch.
static func factor_for(window: Vector2, base: Vector2, os: float, points: float) -> float:
	var fill: float = minf(window.x / maxf(base.x, 1.0), window.y / maxf(base.y, 1.0))
	if fill <= 0.0:
		return 1.0
	return clampf(os * points / fill, 0.05, 1.0)


## Window pixels per OS point on the window's screen: the system scale on macOS (2 on Retina), from the density
## elsewhere (96 dpi is one), in quarter steps.
static func os_scale() -> float:
	var screen: int = DisplayServer.window_get_current_screen()
	if OS.has_feature("macos"):
		return maxf(DisplayServer.screen_get_scale(screen), 1.0)
	var dpi: int = DisplayServer.screen_get_dpi(screen)
	if dpi <= 0:
		return 1.0
	return clampf(snappedf(dpi / 96.0, 0.25), 1.0, 4.0)


## The highest `GameSettings.ui_scale` that still grows the UI on this window: above it the UI would outgrow the
## stretch, so it is the options slider's top end.
func full_setting() -> float:
	var root: Window = get_tree().root
	var fill: float = minf(float(root.size.x) / maxf(root.content_scale_size.x, 1.0),
			float(root.size.y) / maxf(root.content_scale_size.y, 1.0))
	return fill / maxf(os_scale() * _stats.points_per_px, 0.01)


## The window's `content_scale_factor` for the current setting: the share of filling the window (1 is full).
func fill_share() -> float:
	var root: Window = get_tree().root
	return factor_for(Vector2(root.size), Vector2(root.content_scale_size), os_scale(),
			_stats.points_per_px * GameSettings.ui_scale)
