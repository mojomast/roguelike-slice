class_name RingBlock
extends VfxBlock
## Expanding glowing ring drawn as an arc: the visible edge of a shockwave,
## pickup pulses and phase changes.

const KNOWN_PARAMS: Array[String] = ["radius_from", "radius_to", "width", "color", "duration", "segments"]

var _duration := 0.35


func _build() -> void:
	_duration = float(p("duration", 0.35))


func _tick(_dt: float) -> void:
	queue_redraw()


func _start() -> void:
	queue_redraw()


func _finished() -> bool:
	return elapsed >= _duration


func _draw() -> void:
	if not running:
		return
	var t := clampf(elapsed / _duration, 0.0, 1.0)
	var e := 1.0 - pow(1.0 - t, 3.0)
	var r := lerpf(float(p("radius_from", 8.0)), float(p("radius_to", 90.0)), e) * intensity()
	var c := VfxBlock.color_param(p("color", Color(2, 2, 2)), Color(2, 2, 2)) * tint()
	c.a *= 1.0 - t
	var w := float(p("width", 4.0)) * (1.0 - t * 0.7)
	draw_arc(Vector2.ZERO, r, 0.0, TAU, int(p("segments", 48)), c, w, true)
