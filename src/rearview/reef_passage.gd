class_name ReefPassage
extends RefCounted
## Moving walls in normalized rail space. Cosmetic only; leave a clear lane
## between the shelves. Near shelves slide past faster than the distant reef.

const DEEP := Color("061734")
const SHADE := Color("132451")
const LIP := Color("176184")
const GLOW := Color("45f6ee")
const CORAL := Color("ed568b")
const TIP := Color("ffe19c")


static func draw(view: Node2D, distance: float, player: Vector3, reduced: bool) -> void:
	var travel := distance * (0.27 if reduced else 1.0)
	var drift := Vector2.ZERO if reduced else Vector2(-player.x, player.y) * 29.0
	var centre := Vector2(640, 360) + drift * 0.3
	for i in 7:
		var x := i * 260.0 - 250.0 + sin(travel * 0.06 + i) * 80.0
		var pts := PackedVector2Array([Vector2(x, 0), Vector2(x + 90, 0), Vector2(x + 350, 600), Vector2(x + 120, 600)])
		view.draw_polygon(pts, PackedColorArray([Color(GLOW, 0.18), Color(GLOW, 0.04), Color.TRANSPARENT, Color.TRANSPARENT]))
	for i in range(8, -1, -1):
		var z := (i + 1) * 5.0 - fposmod(travel, 5.0)
		if z < 2.0:
			continue
		var row := floori(travel / 5.0) + i
		var scale := 8.0 / z
		for side: int in [-1, 1]:
			var phase := row * 2.17 + side * 0.8
			var offset := Vector2(side * (480 + 50 * sin(phase)), 210 + 65 * cos(phase))
			var at := centre + scale * (offset + drift)
			if absf(at.x - 640) > 640 + scale * 330:
				continue
			view.draw_set_transform(at, 0, Vector2(side * scale, scale))
			_shelf(view, phase, clampf(scale, 0.12, 1.0))
	view.draw_set_transform_matrix(Transform2D.IDENTITY)
	for i in 52:
		var t := fposmod(i * 0.618 + travel * 0.037, 1.0)
		var pos := centre + Vector2.from_angle(i * 2.39) * (140.0 + t * t * 610.0) + drift * t
		view.draw_circle(pos, 1.0 + 2.2 * t, Color(GLOW, sin(PI * t) * 0.65))


static func _shelf(view: Node2D, phase: float, light: float) -> void:
	var ridge := PackedVector2Array([Vector2(-250, 85), Vector2(-174, 43), Vector2(-130, 47),
		Vector2(-60, -12), Vector2(55, -28), Vector2(112, -110), Vector2(230, -135), Vector2(290, -440)])
	var wall := ridge.duplicate()
	wall.append_array(PackedVector2Array([Vector2(670, -530), Vector2(670, 390), Vector2(-300, 390)]))
	view.draw_colored_polygon(wall, DEEP.lerp(SHADE, light))
	view.draw_polyline(ridge, LIP, 13.0)
	view.draw_polyline(ridge, Color(GLOW, light * 0.65), 3.0)
	for i in 4:
		var base := ridge[i + 2]
		var height := 85.0 + 65.0 * sin(phase + i * 1.7)
		var ink := LIP.lerp(CORAL if i % 2 else GLOW, light)
		for fork: int in [-1, 0, 1]:
			var joint := base + Vector2(-15, -height * 0.47)
			var end := joint + Vector2(fork * 37 - 10, -height * 0.56 + absf(fork) * 12)
			view.draw_polyline(PackedVector2Array([base, joint, end]), ink, 10.0)
			view.draw_line(end, end + Vector2(-10, -20), ink, 5.0)
			view.draw_circle(end + Vector2(-10, -20), 5.0, ink.lerp(TIP, light))
