class_name GlowSpriteBlock
extends VfxBlock
## Additive glow quad (orb shader by default) that scales and fades over
## its duration: muzzle flashes, explosion cores, charge orbs.

const KNOWN_PARAMS: Array[String] = ["size", "color", "duration", "scale_from", "scale_to",
	"fade", "loop", "stretch"]

var _duration := 0.15
var _loop := false
var _stopped := false


func _build() -> void:
	_duration = float(p("duration", 0.15))
	_loop = bool(p("loop", false))
	if def.material:
		material = def.material
	else:
		material = preload("res://assets/vfx/materials/orb_glow.tres")


func _start() -> void:
	_stopped = false
	_apply(0.0)


func _tick(_dt: float) -> void:
	var t := fmod(elapsed, _duration) / _duration if _loop and not _stopped else clampf(elapsed / _duration, 0.0, 1.0)
	_apply(t)


func _apply(t: float) -> void:
	var s := lerpf(float(p("scale_from", 1.0)), float(p("scale_to", 1.0)), ease(t, 0.4)) * intensity()
	var stretch: float = p("stretch", 1.0)
	scale = Vector2(s * stretch, s)
	var fade := String(p("fade", "out"))
	var a := 1.0
	if fade == "out":
		a = 1.0 - t
	elif fade == "in_out":
		a = sin(t * PI)
	var c := VfxBlock.color_param(p("color", Color(2, 2, 2)), Color(2, 2, 2)) * tint()
	modulate = Color(c.r, c.g, c.b, c.a * a)
	queue_redraw()


func _stop() -> void:
	_stopped = true


func _finished() -> bool:
	if _loop:
		return _stopped
	return elapsed >= _duration


func _draw() -> void:
	var size := float(p("size", 48.0))
	draw_texture_rect(VfxTextures.get_texture("white"), Rect2(-size * 0.5, -size * 0.5, size, size), false)
