class_name LaunchLogo
extends RefCounted
## Landing times match the four transients in tools/sfx/title_drop.py.

const IMPACT := 1.32
const REVEAL := 1.62
const FONT := preload("res://assets/fonts/Bungee-Regular.ttf")
const INK := Color("100c2c")
const ICE := Color("54f6ff")
const ROSE := Color("ff427e")


static func draw(canvas: Control, t: float) -> void:
	var center := Vector2(canvas.size.x * 0.5, 165)
	var still := Settings.reduced_motion()
	var age := t - IMPACT
	var origin := center + Vector2(205, 0)
	if not still and age >= 0 and age < 0.62:
		var k := age / 0.62
		center += Vector2(sin(t * 102), cos(t * 83)) * 14 * exp(-8 * k) * Settings.shake_scale()
		for i in 32:
			var ray := Vector2.from_angle(i * 2.4)
			var r := (1.0 - pow(1.0 - k, 3)) * (220 + i % 7 * 55)
			canvas.draw_line(origin + ray * r, origin + ray * (r + 110 * (1.0 - k)),
				Color(ICE if i % 2 else ROSE, 1.0 - k), 1 + i % 5, true)
		canvas.draw_arc(origin, 90 + k * 510, 0, TAU, 96, Color(ICE, 1 - k), 7 - k * 6, true)
	var a := FONT.get_string_size("PEW", HORIZONTAL_ALIGNMENT_LEFT, -1, 85).x
	_word(canvas, "SHOTTY", center + Vector2(-72, -49), 94, Color("fff4df"), t - 0.30, still)
	_word(canvas, "PEW", center + Vector2(-80 - a * .5, 42), 85, ICE, t - 0.59, still)
	_word(canvas, "PEW", center + Vector2(-62 + a * .5, 42), 85, ICE, t - 0.79, still)
	_word(canvas, "2", center + Vector2(205, -4), 219, ROSE, age, still)


static func _word(canvas: Control, text: String, pos: Vector2, fs: int, color: Color,
		age: float, still: bool) -> void:
	var progress := clampf(1 + age / (0.36 if text == "2" else 0.18), 0, 1)
	if progress <= 0:
		return
	var alpha := smoothstep(0.0, 0.85, progress)
	var zoom := 1.0
	var squash := 0.0
	if not still:
		zoom += (1 - progress) * (3.7 if text == "2" else 1.55)
		if age > 0:
			squash = 0.16 * sin(age * 35) * exp(-age * 15)
	var xform := Transform2D(-0.045, Vector2(1 + squash, 1 - squash) * zoom, 0.16, pos)
	canvas.draw_set_transform_matrix(xform)
	var x := -FONT.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x * 0.5
	var baseline := Vector2(x, fs * 0.36)
	var edge := Color(INK, alpha)
	var accent := Color(color, alpha)
	canvas.draw_string_outline(FONT, baseline + Vector2(0, 10), text, HORIZONTAL_ALIGNMENT_LEFT,
		-1, fs, 16, edge)
	canvas.draw_string_outline(FONT, baseline, text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, 12, edge)
	canvas.draw_string(FONT, baseline + Vector2(0, 7), text, HORIZONTAL_ALIGNMENT_LEFT,
		-1, fs, accent.darkened(0.61))
	canvas.draw_string(FONT, baseline - Vector2(0, 3), text, HORIZONTAL_ALIGNMENT_LEFT,
		-1, fs, accent.lightened(0.62))
	canvas.draw_string(FONT, baseline, text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, accent)
	canvas.draw_set_transform(Vector2.ZERO)
