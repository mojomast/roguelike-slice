class_name WeaveGlyph
extends RefCounted
## Shared geometry and alpha-preserving colour helpers for animated signatures.

const UP: float = -PI * 0.5
const DOWN: float = PI * 0.5


static func _w(r: float) -> float:
	return maxf(1.4, r * 0.045)


static func _pt(at: Vector2, r: float, ang: float, d: float) -> Vector2:
	return at + Vector2(cos(ang), sin(ang)) * (r * d)


static func _fade(c: Color, k: float) -> Color:
	return Color(c.r, c.g, c.b, c.a * clampf(k, 0.0, 1.0))


static func _mix(c0: Color, c1: Color, k: float) -> Color:
	return Color(c0.lerp(c1, k), c0.a)


static func _ray(batch: WeaveBatch, at: Vector2, r: float, ang: float, d0: float, d1: float,
		w: float, col: Color) -> void:
	batch.line(_pt(at, r, ang, d0), _pt(at, r, ang, d1), w, col)


static func _zig(batch: WeaveBatch, p0: Vector2, p1: Vector2, amp: float, n: int,
		phase: float, w: float, col: Color) -> void:
	var d := p1 - p0
	var nrm := Vector2(-d.y, d.x).normalized() * amp
	var prev := p0
	for i in range(1, n + 1):
		var q := p0 + d * (float(i) / float(n))
		if i < n:
			q += nrm * ((1.0 if i % 2 == 0 else -1.0) * (0.75 + 0.25 * sin(phase + float(i))))
		batch.line(prev, q, w, col)
		prev = q


static func _wave(batch: WeaveBatch, p0: Vector2, p1: Vector2, amp: float, cycles: float,
		n: int, phase: float, w: float, col: Color) -> void:
	var d := p1 - p0
	var nrm := Vector2(-d.y, d.x).normalized() * amp
	var prev := p0 + nrm * sin(phase)
	for i in range(1, n + 1):
		var k := float(i) / float(n)
		var q := p0 + d * k + nrm * sin(phase + k * cycles * TAU)
		batch.line(prev, q, w, col)
		prev = q
