class_name WeaveSigils
extends WeaveGlyph
## Hand-authored animated glyph geometry for the weave: 15 reactions and 14
## combos here, the 30 Fusion Core recipes in WeaveRecipes. Every glyph is a
## handful of WeaveBatch primitives (<= 32, mostly 8-18) built from plain
## trigonometry, so drawing allocates nothing and is a pure function of its
## arguments. `t` is a 0..1 loop: every motion is a whole number of cycles, so
## t = 0 and t = 1 match, and a held `t` (reduced motion) still reads as a
## finished emblem. `a` is the primary and `b` the secondary colour; the
## caller owns alpha and radius. "Up" is -y.

static func has_signature(kind: StringName, id: StringName) -> bool:
	match kind:
		&"reaction":
			match id:
				&"arctoxin", &"brittle", &"cauter", &"collapse", &"combust", &"conduct", \
				&"crystallize", &"entropy", &"nullrot", &"plasma", &"sepsis", &"shatter", \
				&"singularity", &"siphon", &"steam":
					return true
		&"combo":
			match id:
				&"combustor", &"entropy_wheel", &"event_horizon", &"glacier_needle", \
				&"leech_mine", &"plague_garden", &"plasma_fan", &"red_carnival", \
				&"sepsis_burst", &"shatterglass", &"storm_mine", &"sun_lance", \
				&"thunderang", &"void_bloom":
					return true
		&"recipe":
			return WeaveRecipes.has_recipe(id)
	return false


static func draw(batch: WeaveBatch, kind: StringName, id: StringName, at: Vector2,
		radius: float, t: float, a: Color, b: Color) -> void:
	if batch == null or radius <= 0.0:
		return
	match kind:
		&"reaction":
			_reaction(batch, id, at, radius, t, a, b)
		&"combo":
			_combo(batch, id, at, radius, t, a, b)
		&"recipe":
			WeaveRecipes.draw_recipe(batch, id, at, radius, t, a, b)


static func _drop(batch: WeaveBatch, p: Vector2, ln: float, col: Color) -> void:
	batch.gem(p, ln, ln * 0.55, UP, col)


static func _flame(batch: WeaveBatch, p: Vector2, ln: float, flick: float, col: Color) -> void:
	batch.gem(p, ln, ln * 0.5, UP + flick, col)
	batch.gem(p + Vector2(0.0, ln * 0.12), ln * 0.55, ln * 0.26, UP - flick,
		_mix(col, Color.WHITE, 0.55))


static func _flake(batch: WeaveBatch, p: Vector2, r: float, rot: float, w: float,
		col: Color) -> void:
	for i in 3:
		var ang := rot + float(i) * PI / 3.0
		batch.line(_pt(p, r, ang, 1.0), _pt(p, r, ang, -1.0), w, col)


# -------------------------------------------------------------- reactions

static func _reaction(batch: WeaveBatch, id: StringName, at: Vector2, r: float, t: float,
		a: Color, b: Color) -> void:
	var w := _w(r)
	var s := t * TAU
	var pul := 0.5 + 0.5 * sin(s)
	match id:
		&"arctoxin": # shock + poison: a bolt arcing over dripping toxin
			_zig(batch, at + Vector2(-r * 0.85, -r * 0.3), at + Vector2(r * 0.85, -r * 0.3),
				r * 0.3, 6, s, w * 1.4, a)
			batch.arc(at + Vector2(0.0, -r * 0.1), r * 0.95, PI * 1.1, PI * 0.8, w, _fade(a, 0.55))
			for i in 3:
				var fall := fposmod(t + float(i) / 3.0, 1.0)
				_drop(batch, at + Vector2(r * (-0.5 + 0.5 * float(i)), -r * 0.3 + r * 0.95 * fall),
					r * 0.34, _fade(b, 1.0 - fall * 0.85))
			batch.ring(at + Vector2(-r * 0.3, r * 0.62), r * 0.2, w, _fade(b, 0.8))
			batch.ring(at + Vector2(r * 0.34, r * 0.72), r * 0.13, w, _fade(b, 0.6))
		&"brittle": # freeze + poison: a cracked crystal leaking bubbles
			batch.gem(at, r * 1.6, r * 0.85, UP, a)
			_zig(batch, at + Vector2(-r * 0.3, -r * 0.55), at + Vector2(r * 0.1, r * 0.6), r * 0.12, 4, s, w, b)
			_zig(batch, at + Vector2(r * 0.35, -r * 0.2), at + Vector2(-r * 0.4, r * 0.15), r * 0.1, 3, s + 2.0, w, b)
			for i in 3:
				var rise := fposmod(t + float(i) / 3.0, 1.0)
				batch.ring(at + Vector2(r * (0.45 + 0.1 * float(i)) * (1.0 if i != 1 else -1.0),
					r * 0.7 - r * 1.3 * rise), r * (0.08 + 0.07 * float(i)), w, _fade(b, 1.0 - rise))
			for i in 3:
				batch.arc(at, r * 1.0, UP + float(i) * TAU / 3.0 - 0.3, 0.6, w, _fade(a, 0.5))
		&"cauter": # burn + bleed: a hot brand searing a suture shut
			batch.ring(at, r * 0.78, w * 1.4, _fade(a, 0.8))
			batch.line(at + Vector2(0.0, -r * 0.9), at + Vector2(0.0, r * 0.9), w * 1.3, b)
			for i in 4:
				var y := -r * 0.6 + float(i) * r * 0.4
				batch.line(at + Vector2(-r * 0.2, y - r * 0.05), at + Vector2(r * 0.2, y + r * 0.05), w, _fade(a, 0.9))
			_flame(batch, at + Vector2(r * 0.5, -r * 0.3), r * 0.5, 0.2 * sin(s), a)
			_drop(batch, at + Vector2(-r * 0.5, r * 0.35), r * 0.4, b)
			batch.arc(at, r * (0.95 + 0.06 * pul), s, 1.0, w, _fade(a, 0.6))
			batch.arc(at, r * (0.95 + 0.06 * pul), s + PI, 1.0, w, _fade(a, 0.6))
		&"collapse": # burn + void: embers falling into a closing hole
			var close := fposmod(t, 1.0)
			batch.ring(at, r * 0.16, w * 1.8, b)
			batch.ring(at, r * (1.0 - 0.6 * close), w * 1.2, _fade(a, 1.0 - close * 0.5))
			for i in 6:
				_ray(batch, at, r, float(i) * TAU / 6.0 + 0.3, 0.92 - 0.3 * close, 0.55 - 0.2 * close, w, a)
			for i in 3:
				var ang := float(i) * TAU / 3.0 + UP + s
				batch.gem(_pt(at, r, ang, 0.35 + 0.6 * close), r * 0.38, r * 0.16, ang, _fade(b, 1.0))
		&"combust": # burn + poison: the wide blast
			var blast := fposmod(t, 1.0)
			_flame(batch, at + Vector2(0.0, r * 0.05), r * 0.8, 0.12 * sin(s), a)
			for i in 8:
				var ang := float(i) * TAU / 8.0 + PI / 8.0
				batch.gem(_pt(at, r, ang, 0.72), r * (0.5 if i % 2 == 0 else 0.34), r * 0.17, ang, _fade(a, 0.9))
			batch.ring(at, r * (0.6 + 0.4 * blast), w * 1.2, _fade(a, 1.0 - blast))
			for i in 3:
				batch.ring(_pt(at, r, float(i) * TAU / 3.0 + DOWN, 0.5 + 0.1 * pul), r * 0.1, w, b)
		&"conduct": # shock + bleed: lightning running down an open wound
			var dirv := Vector2(cos(-0.55), sin(-0.55))
			var p0 := at - dirv * r
			var p1 := at + dirv * r
			batch.gem(at, r * 2.0, r * 0.26, -0.55, b)
			_zig(batch, p0, p1, r * 0.2, 5, s, w * 1.3, a)
			batch.ring(p0, r * 0.13, w, a)
			batch.ring(p1, r * 0.13, w, a)
			batch.gem(p0.lerp(p1, fposmod(t, 1.0)), r * 0.4, r * 0.2, -0.55 + PI * 0.5, _mix(a, Color.WHITE, 0.6))
			_drop(batch, at + Vector2(r * 0.15, r * 0.65), r * 0.34, b)
		&"crystallize": # freeze + bleed: a drop locked in a growing lattice
			_drop(batch, at + Vector2(0.0, r * 0.05), r * 0.7, b)
			var vx := Vector2(r * 0.72, 0.0)
			var vy := Vector2(0.0, r * 0.95)
			batch.line(at - vy, at + vx, w, a)
			batch.line(at + vx, at + vy, w, a)
			batch.line(at + vy, at - vx, w, a)
			batch.line(at - vx, at - vy, w, a)
			batch.line(at - vy, at + vy, w * 0.7, _fade(a, 0.5))
			batch.line(at - vx, at + vx, w * 0.7, _fade(a, 0.5))
			var grow := 0.3 + 0.15 * pul
			batch.gem(at - vy * 1.1, r * grow, r * 0.14, UP, a)
			batch.gem(at + vy * 1.1, r * grow, r * 0.14, DOWN, a)
			batch.gem(at - vx * 1.25, r * grow, r * 0.14, PI, a)
			batch.gem(at + vx * 1.25, r * grow, r * 0.14, 0.0, a)
		&"entropy": # freeze + void: a spiral that unwinds at different speeds
			for i in 5:
				var dir := 1.0 if i % 2 == 0 else -1.0
				var rad := r * (0.28 + 0.16 * float(i))
				batch.arc(at, rad, dir * s + float(i) * 1.3, PI * (1.55 - 0.2 * float(i)), w * (1.5 - 0.1 * float(i)),
					a if i % 2 == 0 else b)
			batch.ring(at, r * 0.09, w, _mix(a, b, 0.5))
			for i in 3:
				var ang := -s + float(i) * TAU / 3.0
				batch.gem(_pt(at, r, ang, 1.0), r * 0.28, r * 0.12, ang + PI * 0.5, _fade(a, 0.8))
		&"nullrot": # poison + void: a hole eating the target, spores falling
			batch.ring(at, r * 0.36, w * 2.0, b)
			batch.ring(at, r * 0.18, w, _fade(a, 0.7))
			for i in 3:
				batch.arc(at, r * 0.72, float(i) * TAU / 3.0 + s / 3.0, 1.3, w * 1.2, _fade(b, 0.8))
			for i in 3:
				_ray(batch, at, r, float(i) * TAU / 3.0 + 0.5, 0.4, 0.62, w, _fade(a, 0.8))
			for i in 4:
				var fall := fposmod(t + float(i) * 0.25, 1.0)
				batch.ring(at + Vector2(r * (-0.75 + 0.5 * float(i)), -r * 0.95 + r * 1.9 * fall),
					r * 0.09, w, _fade(a, 1.0 - fall))
		&"plasma": # burn + shock: a flared star with field loops
			batch.gem(at, r * 1.7, r * 0.3, 0.0, _mix(a, Color.WHITE, 0.45))
			batch.gem(at, r * 1.7, r * 0.3, DOWN, _mix(a, Color.WHITE, 0.45))
			batch.ring(at, r * (0.28 + 0.07 * pul), w * 1.3, a)
			for i in 4:
				batch.arc(at, r * 0.8, s * (1.0 if i % 2 == 0 else -1.0) + float(i) * PI * 0.5, PI * 0.45, w,
					a if i % 2 == 0 else b)
			for i in 4:
				var ang := float(i) * PI * 0.5 + PI * 0.25
				batch.gem(_pt(at, r, ang, 0.72), r * 0.3, r * 0.1, ang, _fade(b, 0.9))
		&"sepsis": # poison + bleed: a trefoil of infection around a bleed
			var base := UP + t * TAU / 3.0
			for i in 3:
				var ang := base + float(i) * TAU / 3.0
				batch.arc(_pt(at, r, ang, 0.38), r * 0.5, ang - PI * 0.75, PI * 1.5, w * 1.4, a)
			batch.ring(at, r * 0.14, w * 1.2, b)
			_drop(batch, at + Vector2(0.0, r * 0.02), r * 0.22, b)
			for i in 3:
				var ph := fposmod(t + float(i) / 3.0, 1.0)
				batch.ring(_pt(at, r, base + float(i) * TAU / 3.0 + PI / 3.0, 0.7 + 0.3 * ph),
					r * 0.09, w, _fade(b, 1.0 - ph))
		&"shatter": # shock + freeze: cracked ice bursting
			for i in 5:
				var ang := float(i) * 1.3 + 0.35
				var mid := _pt(at, r, ang, 0.38)
				var far := _pt(at, r, ang + 0.2 * (1.0 if i % 2 == 0 else -1.0), 0.7 + 0.04 * float(i))
				batch.line(at, mid, w * 1.2, a)
				batch.line(mid, far, w, _fade(a, 0.8))
			for i in 4:
				var ph := fposmod(t + float(i) * 0.25, 1.0)
				var ang := float(i) * TAU / 4.0 + 0.6
				batch.gem(_pt(at, r, ang, 0.5 + 0.5 * ph), r * 0.4, r * 0.16, ang, _fade(b, 1.0 - ph * 0.7))
			_zig(batch, at + Vector2(-r * 0.15, -r), at + Vector2(r * 0.15, r), r * 0.2, 5, s, w * 1.2, _mix(b, Color.WHITE, 0.5))
		&"singularity": # shock + void: lightning dragged into a point
			for i in 4:
				var ang := t * PI * 0.5 + float(i) * PI * 0.5
				var col := a if i % 2 == 0 else b
				batch.line(_pt(at, r, ang, 1.0), _pt(at, r, ang + 0.7, 0.62), w * 1.2, col)
				batch.line(_pt(at, r, ang + 0.7, 0.62), _pt(at, r, ang + 1.5, 0.3), w * 1.2, col)
			batch.ring(at, r * 0.2, w * 2.0, b)
			batch.ring(at, r * (0.35 + 0.1 * pul), w, _fade(a, 0.7))
			batch.gem(at, r * 0.5, r * 0.1, s, _mix(a, Color.WHITE, 0.6))
			batch.gem(at, r * 0.5, r * 0.1, s + PI * 0.5, _mix(a, Color.WHITE, 0.6))
		&"siphon": # bleed + void: blood spiralling into a hungry ring
			batch.ring(at, r * 0.22, w * 1.8, b)
			batch.arc(at, r * 0.4, s, PI * 0.8, w, _fade(b, 0.8))
			batch.ring(at, r * 0.98, w, _fade(b, 0.35))
			for i in 3:
				var ph := fposmod(t + float(i) / 3.0, 1.0)
				var ang := float(i) * TAU / 3.0 + ph * 1.6
				var d := 1.0 - 0.78 * ph
				batch.line(_pt(at, r, ang - 0.25, d + 0.18), _pt(at, r, ang, d), w, _fade(a, 0.7))
				batch.gem(_pt(at, r, ang, d), r * 0.34, r * 0.2, ang + PI, _fade(a, 1.0))
		&"steam": # burn + freeze: hot and cold wisps rising from a seam
			batch.line(at + Vector2(-r * 0.9, r * 0.75), at + Vector2(0.0, r * 0.75), w * 1.4, a)
			batch.line(at + Vector2(0.0, r * 0.75), at + Vector2(r * 0.9, r * 0.75), w * 1.4, b)
			_wave(batch, at + Vector2(-r * 0.4, r * 0.7), at + Vector2(-r * 0.4, -r * 0.9), r * 0.16, 1.5, 3, s, w, _fade(a, 0.9))
			_wave(batch, at + Vector2(r * 0.4, r * 0.7), at + Vector2(r * 0.4, -r * 0.9), r * 0.16, 1.5, 3, s + PI, w, _fade(b, 0.9))
			for i in 3:
				var ph := fposmod(t + float(i) / 3.0, 1.0)
				batch.ring(at + Vector2(r * (float(i) - 1.0) * 0.35, r * 0.55 - r * 1.2 * ph),
					r * (0.15 + 0.2 * ph), w, _fade(_mix(a, b, ph), 1.0 - ph))


# ----------------------------------------------------------------- combos

static func _combo(batch: WeaveBatch, id: StringName, at: Vector2, r: float, t: float,
		a: Color, b: Color) -> void:
	var w := _w(r)
	var s := t * TAU
	var pul := 0.5 + 0.5 * sin(s)
	match id:
		&"combustor": # helix + burn + poison
			var top := at + Vector2(0.0, -r * 0.7)
			var bot := at + Vector2(0.0, r * 0.95)
			_wave(batch, top, bot, r * 0.42, 1.5, 5, s, w * 1.3, a)
			_wave(batch, top, bot, r * 0.42, 1.5, 5, s + PI, w * 1.3, b)
			_flame(batch, at + Vector2(0.0, -r * 0.82), r * 0.62, 0.15 * sin(s), a)
			batch.ring(at + Vector2(-r * 0.7, r * 0.7), r * 0.12, w, _fade(b, 0.8))
			batch.ring(at + Vector2(r * 0.72, r * 0.45), r * 0.09, w, _fade(b, 0.8))
		&"entropy_wheel": # orbit + phase + void
			batch.ring(at, r * 0.9, w, _fade(a, 0.45))
			batch.ring(at, r * 0.2, w * 1.6, b)
			for i in 6:
				var ang := s + float(i) * TAU / 6.0
				var ph := 0.4 + 0.6 * (0.5 + 0.5 * sin(s + float(i) * 1.05))
				batch.gem(_pt(at, r, ang, 0.9), r * 0.32, r * 0.16, ang + PI * 0.5, _fade(a, ph))
			for i in 3:
				batch.arc(at, r * 0.55, -s + float(i) * TAU / 3.0, 1.0, w, _fade(b, 0.8))
		&"event_horizon": # orbit + return + void
			var e := s + TAU * 0.8
			var tip := _pt(at, r, e, 0.85)
			var tng := Vector2(-sin(e), cos(e))
			var nor := Vector2(cos(e), sin(e))
			batch.ring(at, r * 0.32, w * 2.0, _mix(a, Color.WHITE, 0.4))
			batch.arc(at, r * 0.85, s, TAU * 0.8, w * 1.2, a)
			batch.arc(at, r * 0.55, -s, PI, w, _fade(b, 0.8))
			batch.line(tip, tip - tng * r * 0.28 + nor * r * 0.2, w * 1.3, a)
			batch.line(tip, tip - tng * r * 0.28 - nor * r * 0.2, w * 1.3, a)
			for i in 4:
				_ray(batch, at, r, float(i) * PI * 0.5 + PI * 0.25, 0.4, 0.5 + 0.08 * pul, w, _fade(b, 0.8))
		&"glacier_needle": # beam + homing + freeze
			var ang := -PI * 0.3
			var dir := Vector2(cos(ang), sin(ang))
			var tip := at + dir * r * 0.8
			batch.gem(at, r * 2.0, r * 0.22, ang, a)
			for i in 4:
				batch.arc(tip, r * (0.34 + 0.04 * pul), s + float(i) * PI * 0.5 - 0.3, 0.6, w, b)
			var tail := at - dir * r * 0.75
			batch.gem(tail, r * 0.5, r * 0.14, ang + 0.7, _fade(a, 0.8))
			batch.gem(tail, r * 0.5, r * 0.14, ang - 0.7, _fade(a, 0.8))
			_flake(batch, tail - dir * r * 0.1, r * 0.2, ang, w, _fade(b, 0.8))
		&"leech_mine": # mine + leech + bleed
			batch.ring(at, r * 0.5, w * 1.5, a)
			for i in 6:
				_ray(batch, at, r, float(i) * TAU / 6.0 + UP, 0.5, 0.78, w * 1.2, a)
			_drop(batch, at, r * 0.5 + r * 0.06 * pul, b)
			batch.arc(at, r * 0.95, s, 0.9, w, _fade(b, 0.8))
			batch.arc(at, r * 0.95, s + PI, 0.9, w, _fade(b, 0.8))
			for i in 2:
				var ph := fposmod(t + float(i) * 0.5, 1.0)
				var ang := float(i) * PI + 0.5
				batch.gem(_pt(at, r, ang, 1.0 - 0.45 * ph), r * 0.26, r * 0.14, ang + PI, _fade(b, 1.0 - ph * 0.3))
		&"plague_garden": # mine + explode + poison
			batch.ring(at, r * 0.36, w * 1.4, a)
			for i in 4:
				_ray(batch, at, r, float(i) * PI * 0.5 + PI * 0.25, 0.36, 0.52, w, a)
			var bloom := 0.85 + 0.15 * pul
			for i in 5:
				var ang := UP + (float(i) - 2.0) * 0.62
				batch.gem(_pt(at + Vector2(0.0, r * 0.1), r, ang, 0.7 * bloom), r * 0.62, r * 0.26, ang, _fade(b, 0.9))
			for i in 4:
				var rise := fposmod(t + float(i) * 0.25, 1.0)
				batch.ring(at + Vector2(r * (-0.6 + 0.4 * float(i)), r * 0.85 - r * 1.4 * rise),
					r * 0.08, w, _fade(b, 1.0 - rise))
		&"plasma_fan": # spread + fork + shock
			var pivot := at + Vector2(0.0, r * 0.85)
			batch.ring(pivot, r * 0.1, w, a)
			for i in 5:
				var ang := UP + (float(i) - 2.0) * 0.42
				var tipp := pivot + Vector2(cos(ang), sin(ang)) * r * 1.65
				batch.line(pivot, tipp, w * (1.5 if i == 2 else 1.1), a)
				batch.gem(tipp, r * 0.26, r * 0.12, ang, _fade(b, 0.5 + 0.5 * sin(s + float(i))))
				if i % 2 == 0:
					var fk := pivot + Vector2(cos(ang), sin(ang)) * r * 1.05
					batch.line(fk, tipp + Vector2(cos(ang + 0.5), sin(ang + 0.5)) * r * 0.25, w, b)
					batch.line(fk, tipp + Vector2(cos(ang - 0.5), sin(ang - 0.5)) * r * 0.25, w, b)
		&"red_carnival": # burst + split + bleed
			var vx := Vector2(r * 0.55, 0.0)
			var vy := Vector2(0.0, r * 0.55)
			batch.line(at - vy, at + vx, w, a)
			batch.line(at + vx, at + vy, w, a)
			batch.line(at + vy, at - vx, w, a)
			batch.line(at - vx, at - vy, w, a)
			_drop(batch, at, r * 0.5 + r * 0.08 * pul, b)
			for i in 4:
				var ang := float(i) * PI * 0.5 + t * PI * 0.5
				var col := a if i % 2 == 0 else b
				batch.gem(_pt(at, r, ang + 0.38, 0.78), r * 0.42, r * 0.18, ang + 0.38, col)
				batch.gem(_pt(at, r, ang - 0.38, 0.78), r * 0.42, r * 0.18, ang - 0.38, col)
		&"sepsis_burst": # burst + poison + bleed
			for i in 6:
				var ang := float(i) * TAU / 6.0 + t * TAU / 6.0
				_ray(batch, at, r, ang, 0.3, 0.72, w * 1.2, a)
				batch.ring(_pt(at, r, ang, 0.88), r * (0.1 + 0.04 * sin(s + float(i))), w, b)
			batch.ring(at, r * 0.2, w * 1.4, a)
			_drop(batch, at, r * 0.3, b)
		&"shatterglass": # beam + shock + freeze
			var sep := r * 0.1 * (1.0 + pul)
			var l0 := at + Vector2(-sep, 0.0)
			var r0 := at + Vector2(sep, 0.0)
			batch.line(l0 + Vector2(0.0, -r), l0 + Vector2(-r * 0.7, r * 0.2), w, a)
			batch.line(l0 + Vector2(-r * 0.7, r * 0.2), l0 + Vector2(0.0, r), w, a)
			batch.line(l0 + Vector2(0.0, -r), l0 + Vector2(0.0, r), w * 0.8, _fade(a, 0.6))
			batch.line(r0 + Vector2(0.0, -r), r0 + Vector2(r * 0.7, -r * 0.2), w, a)
			batch.line(r0 + Vector2(r * 0.7, -r * 0.2), r0 + Vector2(0.0, r), w, a)
			batch.line(r0 + Vector2(0.0, -r), r0 + Vector2(0.0, r), w * 0.8, _fade(a, 0.6))
			_zig(batch, at + Vector2(0.0, -r * 1.05), at + Vector2(0.0, r * 1.05), r * 0.14, 6, s, w * 1.5, b)
		&"storm_mine": # mine + lightning + shock
			var top := at + Vector2(0.0, r * 0.3)
			batch.ring(top, r * 0.38, w * 1.4, a)
			for i in 6:
				_ray(batch, top, r, float(i) * TAU / 6.0 + UP, 0.38, 0.58, w * 1.2, a)
			_zig(batch, at + Vector2(r * 0.15, -r * 0.95), top + Vector2(0.0, -r * 0.4), r * 0.2, 5, s, w * 1.4, b)
			batch.ring(top + Vector2(0.0, -r * 0.4), r * (0.1 + 0.2 * fposmod(t, 1.0)), w, _fade(b, 1.0 - fposmod(t, 1.0)))
			batch.arc(at + Vector2(0.0, -r * 0.5), r * 0.45, PI * 1.05, PI * 0.9, w, _fade(a, 0.6))
			batch.arc(at + Vector2(r * 0.1, -r * 0.5), r * 0.62, PI * 1.15, PI * 0.7, w, _fade(a, 0.4))
		&"sun_lance": # spread + pierce + burn
			batch.ring(at, r * 0.4, w * 1.6, a)
			for i in 8:
				var ang := float(i) * TAU / 8.0 + t * TAU / 8.0
				_ray(batch, at, r, ang, 0.5, 0.64 + (0.14 if i % 2 == 0 else 0.0), w * 1.2, _fade(a, 0.9))
			batch.gem(at, r * 2.1, r * 0.2, UP, b)
			batch.gem(at + Vector2(0.0, r * 0.1), r * 1.5, r * 0.14, UP - 0.5, _fade(b, 0.8))
			batch.gem(at + Vector2(0.0, r * 0.1), r * 1.5, r * 0.14, UP + 0.5, _fade(b, 0.8))
			batch.ring(at, r * 0.2 * (0.9 + 0.2 * pul), w, _mix(a, Color.WHITE, 0.6))
		&"thunderang": # boomerang + chain + shock
			var rot := s * 2.0
			var p := _pt(at, r, s, 0.7)
			batch.arc(at, r * 0.7, s - 2.2, TAU * 0.55, w, _fade(a, 0.45))
			batch.line(p, p + Vector2(cos(rot + 0.9), sin(rot + 0.9)) * r * 0.5, w * 2.0, a)
			batch.line(p, p + Vector2(cos(rot - 0.9), sin(rot - 0.9)) * r * 0.5, w * 2.0, a)
			var n0 := at + Vector2(-r * 0.7, -r * 0.55)
			var n1 := at + Vector2(r * 0.8, -r * 0.1)
			var n2 := at + Vector2(-r * 0.1, r * 0.8)
			batch.ring(n0, r * 0.1, w, b)
			batch.ring(n1, r * 0.1, w, b)
			batch.ring(n2, r * 0.1, w, b)
			_zig(batch, n0, n1, r * 0.12, 3, s, w, b)
			_zig(batch, n1, n2, r * 0.12, 3, s + 1.0, w, b)
		&"void_bloom": # wave + spawn + void
			batch.ring(at, r * 0.14, w * 2.0, b)
			var bloom := 0.85 + 0.15 * pul
			for i in 6:
				var ang := float(i) * TAU / 6.0 + t * TAU / 6.0
				batch.gem(_pt(at, r, ang, 0.5 * bloom), r * 0.8, r * 0.34, ang, _fade(a if i % 2 == 0 else b, 0.9))
			for i in 2:
				var ph := fposmod(t + float(i) * 0.5, 1.0)
				batch.ring(at, r * (0.4 + 0.6 * ph), w, _fade(b, 1.0 - ph))
			for i in 3:
				var ang := float(i) * TAU / 3.0 + UP + 0.5
				batch.gem(_pt(at, r, ang, 0.98), r * 0.2, r * 0.1, ang, _fade(a, 0.8))
