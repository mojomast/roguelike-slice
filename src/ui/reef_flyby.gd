class_name ReefFlyby
extends RefCounted
## Cosmetic projection shared by the boot fly-through and menu idle loop.

const VISTA := preload("res://assets/rearview/neon_reef/tunnel_far.png")
const RIBS := [preload("res://assets/rearview/neon_reef/tunnel_ring_a.png"),
	preload("res://assets/rearview/neon_reef/tunnel_ring_b.png")]
const SHIP := preload("res://assets/rearview/ship/ship_rear.png")
const LEFT := preload("res://assets/rearview/ship/ship_bank_left.png")
const RIGHT := preload("res://assets/rearview/ship/ship_bank_right.png")
const DIVE := preload("res://assets/rearview/ship/ship_pitch_down.png")


static func draw(canvas: Control, clock: float, menu: bool) -> void:
	var still := Settings.reduced_motion()
	var t := 0.0 if still else clock
	var sz := canvas.size
	var center := sz * 0.5
	var scale := maxf(sz.x / 1280.0, sz.y / 720.0)
	var bank := 0.0 if menu else sin(t * 2.6) * sin(clampf(t / 4.0, 0, 1) * PI)
	var focus := center + Vector2(-bank * 102.0, sin(t * 1.6) * 22.0) * scale
	var extent := Vector2(1536, 864) * scale
	canvas.draw_texture_rect(VISTA, Rect2(focus - extent * 0.5, extent), false)
	var travel := t * (0.22 if menu else 2.6)
	for i in range(6, -1, -1):
		var depth := i + 1.0 - fposmod(travel, 1.0)
		var width := 1760.0 * scale / maxf(depth, 0.45)
		var rib: Texture2D = RIBS[(i + floori(travel)) % 2]
		var alpha := smoothstep(0.4, 0.9, depth) * (1.0 - smoothstep(4.0, 7.0, depth))
		canvas.draw_texture_rect(rib, Rect2(focus - Vector2.ONE * width * 0.5, Vector2.ONE * width),
			false, Color(Color.WHITE, alpha))
	canvas.draw_rect(Rect2(Vector2.ZERO, sz), Color(0.017, 0.022, 0.09, 0.77 if menu else 0.33))
	if not menu and not still:
		for i in 72:
			var k := fposmod(i * 0.618 + t * (0.6 + 0.04 * (i % 8)), 1.0)
			var ray := Vector2.from_angle(i * 2.4) * scale
			var pos := focus + ray * (80.0 + 810.0 * k * k)
			canvas.draw_line(pos, pos + ray * k * k * 150, Color(0.7, 1, 1, k), 1.6, true)
	var ship := SHIP
	if bank < -0.32:
		ship = LEFT
	elif bank > 0.32:
		ship = RIGHT
	elif not menu and t < 0.5:
		ship = DIVE
	var anchor := center + Vector2(bank * 198.0, 90.0 + sin(t * 2.7) * 28.0) * scale
	var width := lerpf(760.0, 334.0, smoothstep(0.0, 1.2, t)) * scale
	if menu:
		anchor = center + Vector2(sin(t * 0.8) * 14, -12 + sin(t * 1.8) * 5)
		width = 232.0
	elif still:
		width = 334.0 * scale
	var square := Vector2.ONE * width
	canvas.draw_texture_rect(ship, Rect2(anchor - square * 0.5, square), false)
