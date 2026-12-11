class_name ShockRing
extends Node2D
## Expanding, fading ring. Tween `progress` from 0 to 1.

var color := Color.WHITE
var max_radius := 80.0
var progress := 0.0:
	set(v):
		progress = v
		queue_redraw()


func _draw() -> void:
	var r := max_radius * progress
	var a := 1.0 - progress
	draw_arc(Vector2.ZERO, r, 0.0, TAU, 48, Color(Palette.glow(color, 1.5), a), 2.0 + 6.0 * a)
