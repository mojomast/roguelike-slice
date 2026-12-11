class_name PlaceholderArt
extends RefCounted
## Vector stand-ins drawn with CanvasItem calls, one per asset key family.
## Every shape faces right (+X) like the real art; `flip` mirrors it.
## Colours above 1.0 bloom under HDR 2D glow.


static func draw(ci: CanvasItem, key: String, size: Vector2, t: float, flip: bool, tint: Color,
		origin: Vector2 = Vector2.ZERO) -> void:
	ci.draw_set_transform(origin, 0.0, Vector2(-1, 1) if flip else Vector2.ONE)
	var h := size * 0.5
	if key == "player_ship":
		_ship(ci, h, t)
	elif key == "option":
		_option(ci, h, t)
	elif key == "enemy_dart":
		_dart(ci, h, t, tint)
	elif key == "enemy_weaver":
		_weaver(ci, h, t, tint)
	elif key == "enemy_turret":
		_turret(ci, h, t, tint)
	elif key == "enemy_spinner":
		_spinner(ci, h, t, tint)
	elif key.begins_with("boss_") and key.ends_with("_core"):
		_core(ci, h, t)
	elif key.begins_with("boss_"):
		_boss(ci, h, t)
	elif key == "capsule":
		_capsule(ci, h, t)
	elif key == "bullet_missile":
		_missile(ci, h, t)
	else:
		_unknown(ci, h, key)
	ci.draw_set_transform(Vector2.ZERO)


static func _poly(ci: CanvasItem, pts: Array, c: Color) -> void:
	ci.draw_colored_polygon(PackedVector2Array(pts), c)


static func _outline(ci: CanvasItem, pts: Array, c: Color, w: float = 1.5) -> void:
	var p := PackedVector2Array(pts)
	p.append(pts[0])
	ci.draw_polyline(p, c, w, true)


static func _ship(ci: CanvasItem, h: Vector2, t: float) -> void:
	var flame := 0.75 + 0.25 * sin(t * 40.0)
	_poly(ci, [Vector2(-h.x * 0.8, -h.y * 0.3), Vector2(-h.x * (0.8 + 0.6 * flame), 0),
		Vector2(-h.x * 0.8, h.y * 0.3)], Palette.glow(Palette.PLAYER_ACCENT, 2.2))
	var hull := [Vector2(h.x, 0), Vector2(h.x * 0.2, -h.y * 0.45), Vector2(-h.x * 0.55, -h.y),
		Vector2(-h.x * 0.8, -h.y * 0.35), Vector2(-h.x * 0.8, h.y * 0.35),
		Vector2(-h.x * 0.55, h.y), Vector2(h.x * 0.2, h.y * 0.45)]
	_poly(ci, hull, Palette.PLAYER.darkened(0.55))
	_outline(ci, hull, Palette.glow(Palette.PLAYER, 1.4), 2.0)
	_poly(ci, [Vector2(h.x * 0.55, 0), Vector2(h.x * 0.05, -h.y * 0.22), Vector2(-h.x * 0.15, 0),
		Vector2(h.x * 0.05, h.y * 0.22)], Palette.glow(Palette.PLAYER, 2.0))


static func _option(ci: CanvasItem, h: Vector2, t: float) -> void:
	var r := minf(h.x, h.y)
	var pulse := 1.0 + 0.12 * sin(t * 9.0)
	ci.draw_circle(Vector2.ZERO, r * pulse, Palette.OPTION.darkened(0.5))
	ci.draw_circle(Vector2.ZERO, r * 0.55 * pulse, Palette.glow(Palette.OPTION, 2.4))
	ci.draw_arc(Vector2.ZERO, r * pulse, t * 4.0, t * 4.0 + PI * 1.3, 16, Palette.glow(Palette.OPTION, 1.6), 1.5, true)


static func _dart(ci: CanvasItem, h: Vector2, t: float, tint: Color) -> void:
	var c := Palette.ENEMY * tint
	var body := [Vector2(h.x, 0), Vector2(-h.x * 0.4, -h.y), Vector2(-h.x * 0.1, 0), Vector2(-h.x * 0.4, h.y)]
	_poly(ci, body, c.darkened(0.45))
	_outline(ci, body, Palette.glow(c, 1.3), 2.0)
	ci.draw_circle(Vector2(h.x * 0.15, 0), h.y * 0.22, Palette.glow(c, 2.2 + sin(t * 12.0) * 0.4))


static func _weaver(ci: CanvasItem, h: Vector2, t: float, tint: Color) -> void:
	var c := Palette.ENEMY_ALT * tint
	var flap := 0.75 + 0.25 * sin(t * 10.0)
	_poly(ci, [Vector2(0, -h.y * 0.2), Vector2(-h.x * 0.8, -h.y * flap), Vector2(-h.x * 0.3, 0)], c.darkened(0.2))
	_poly(ci, [Vector2(0, h.y * 0.2), Vector2(-h.x * 0.8, h.y * flap), Vector2(-h.x * 0.3, 0)], c.darkened(0.2))
	var body := [Vector2(h.x, 0), Vector2(0, -h.y * 0.45), Vector2(-h.x * 0.6, 0), Vector2(0, h.y * 0.45)]
	_poly(ci, body, c.darkened(0.5))
	_outline(ci, body, Palette.glow(c, 1.4), 2.0)
	ci.draw_circle(Vector2(h.x * 0.2, 0), h.y * 0.16, Palette.glow(Palette.GOLD, 2.0))


static func _turret(ci: CanvasItem, h: Vector2, _t: float, tint: Color) -> void:
	var c := Palette.ENEMY * tint
	ci.draw_rect(Rect2(-h.x * 0.9, h.y * 0.35, h.x * 1.8, h.y * 0.65), c.darkened(0.6))
	ci.draw_circle(Vector2(0, h.y * 0.35), h.x * 0.6, c.darkened(0.4))
	ci.draw_arc(Vector2(0, h.y * 0.35), h.x * 0.6, PI, TAU, 20, Palette.glow(c, 1.4), 2.0, true)
	ci.draw_line(Vector2(0, h.y * 0.1), Vector2(h.x, -h.y * 0.5), Palette.glow(c, 1.2), h.y * 0.22, true)
	ci.draw_circle(Vector2(0, h.y * 0.15), h.y * 0.15, Palette.glow(Palette.GOLD, 2.0))


static func _spinner(ci: CanvasItem, h: Vector2, t: float, tint: Color) -> void:
	var c := Palette.ENEMY_ALT * tint
	var r := minf(h.x, h.y)
	var hex := []
	for i in 6:
		hex.append(Vector2.from_angle(TAU * i / 6.0 + t * 0.8) * r * 0.75)
	_poly(ci, hex, c.darkened(0.55))
	_outline(ci, hex, Palette.glow(c, 1.4), 2.5)
	for i in 4:
		var a := TAU * i / 4.0 - t * 2.5
		ci.draw_line(Vector2.from_angle(a) * r * 0.3, Vector2.from_angle(a) * r, Palette.glow(c, 1.6), 3.0, true)
	ci.draw_circle(Vector2.ZERO, r * 0.28, Palette.glow(Palette.DANGER, 2.0 + sin(t * 8.0) * 0.5))


static func _boss(ci: CanvasItem, h: Vector2, t: float) -> void:
	var c := Palette.BOSS
	var hull := [Vector2(h.x, -h.y * 0.25), Vector2(h.x * 0.55, -h.y * 0.75), Vector2(-h.x * 0.2, -h.y),
		Vector2(-h.x, -h.y * 0.55), Vector2(-h.x * 0.75, 0), Vector2(-h.x, h.y * 0.55),
		Vector2(-h.x * 0.2, h.y), Vector2(h.x * 0.55, h.y * 0.75), Vector2(h.x, h.y * 0.25)]
	_poly(ci, hull, c.darkened(0.7))
	_outline(ci, hull, Palette.glow(c, 1.3), 3.0)
	for i in 3:
		var y := (i - 1) * h.y * 0.55
		ci.draw_rect(Rect2(-h.x * 0.7, y - 6, h.x * 0.9, 12), c.darkened(0.4))
		ci.draw_rect(Rect2(-h.x * 0.75, y - 4, 10, 8), Palette.glow(Palette.GOLD, 1.5 + 0.5 * sin(t * 6.0 + i)))
	ci.draw_arc(Vector2.ZERO, h.y * 0.42, 0, TAU, 40, Palette.glow(c, 1.2), 2.0, true)


static func _core(ci: CanvasItem, h: Vector2, t: float) -> void:
	var r := minf(h.x, h.y)
	var pulse := 1.0 + 0.1 * sin(t * 7.0)
	ci.draw_circle(Vector2.ZERO, r * pulse, Palette.CORE.darkened(0.5))
	ci.draw_circle(Vector2.ZERO, r * 0.65 * pulse, Palette.glow(Palette.CORE, 2.6))
	ci.draw_arc(Vector2.ZERO, r * 1.15, -t * 3.0, -t * 3.0 + PI, 20, Palette.glow(Palette.CORE, 1.5), 2.0, true)


static func _capsule(ci: CanvasItem, h: Vector2, t: float) -> void:
	var r := minf(h.x, h.y)
	var glow := 1.6 + 0.6 * sin(t * 10.0)
	ci.draw_circle(Vector2.ZERO, r, Palette.CAPSULE.darkened(0.45))
	ci.draw_arc(Vector2.ZERO, r, 0, TAU, 20, Palette.glow(Palette.CAPSULE, glow), 2.5, true)
	var font := ThemeDB.fallback_font
	ci.draw_string(font, Vector2(-r * 0.45, r * 0.45), "P", HORIZONTAL_ALIGNMENT_LEFT, -1,
		int(r * 1.3), Palette.glow(Palette.GOLD, 1.8))


static func _missile(ci: CanvasItem, h: Vector2, t: float) -> void:
	_poly(ci, [Vector2(h.x, 0), Vector2(h.x * 0.3, -h.y), Vector2(-h.x, -h.y * 0.7), Vector2(-h.x, h.y * 0.7),
		Vector2(h.x * 0.3, h.y)], Palette.MISSILE.darkened(0.3))
	ci.draw_circle(Vector2(-h.x, 0), h.y * (0.9 + 0.3 * sin(t * 50.0)), Palette.glow(Palette.PLAYER_ACCENT, 2.6))


static func _unknown(ci: CanvasItem, h: Vector2, key: String) -> void:
	ci.draw_rect(Rect2(-h, h * 2.0), Color(1, 0, 1, 0.5))
	ci.draw_string(ThemeDB.fallback_font, Vector2(-h.x, 0), key, HORIZONTAL_ALIGNMENT_LEFT, -1, 10)
