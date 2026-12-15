class_name PrecisionView
extends Node2D
## Hitbox-local, so sprite banking and invulnerability blink cannot move or dim it.

var core_radius := 0.0
var remaining_fraction := 0.0
var _window := 0.0


func refresh(radius: float, seconds: float) -> void:
	if seconds <= 0.0:
		_window = 0.0
	else:
		_window = maxf(_window, seconds)
	var fraction := seconds / _window if _window > 0.0 else 0.0
	if radius == core_radius and fraction == remaining_fraction:
		return
	core_radius = radius
	remaining_fraction = fraction
	queue_redraw()


func _draw() -> void:
	var ink := Palette.BG.darkened(0.8)
	if core_radius > 0.0:
		draw_circle(Vector2.ZERO, core_radius + 2.0, ink)
		draw_circle(Vector2.ZERO, core_radius, Palette.TEXT.lightened(0.8))
	if remaining_fraction > 0.0:
		var radius := maxf(13.0, core_radius + 5.0)
		var start := -TAU / 4.0
		draw_arc(Vector2.ZERO, radius, start, start + TAU, 48, ink, 4.0, true)
		draw_arc(Vector2.ZERO, radius, start, start + TAU * remaining_fraction,
			48, Palette.PLAYER_ACCENT, 2.0, true)
