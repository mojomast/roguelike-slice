class_name WeaveRecipes
extends WeaveGlyph
## Signature glyphs for the 30 Fusion Core recipes (data/fusion/recipes).
## Each one fuses the motifs of its essences: kinetic = ricochet tracer,
## split = fanned shards, beam = long lance, pierce = rail spear, arc =
## lightning, blast = starburst, wave = sine and rings. WeaveSigils owns the
## public entry point and forwards here. Same rules as there: <= 32 batch
## calls, no allocation, `t` is a seamless 0..1 loop, "up" is -y.

static func has_recipe(id: StringName) -> bool:
	match id:
		&"arc_lancer", &"bone_saw", &"boomstick", &"coilgun", &"death_blossom", \
		&"fork_lightning", &"gauss_storm", &"harmonic_lance", &"hemo_pulse", \
		&"lance_burst", &"maelstrom", &"needle_storm", &"omega_shotty", &"overcurrent", \
		&"pew_pew_protocol", &"prism_cannon", &"rail_of_god", &"railstorm", &"red_tide", \
		&"ricochet_reactor", &"shotty_pew_pew", &"shrapnel_tide", &"singularity", \
		&"solar_flare", &"sonic_spear", &"static_rain", &"supernova", &"thunderclap", \
		&"tidal_shock", &"twin_sun":
			return true
	return false


static func _ecg(i: int, r: float, amp: float) -> Vector2:
	match i:
		0:
			return Vector2(-r, 0.0)
		1:
			return Vector2(-r * 0.55, 0.0)
		2:
			return Vector2(-r * 0.4, -r * 0.15 * amp)
		3:
			return Vector2(-r * 0.2, r * 0.2 * amp)
		4:
			return Vector2(0.0, -r * 0.8 * amp)
		5:
			return Vector2(r * 0.18, r * 0.55 * amp)
		6:
			return Vector2(r * 0.34, 0.0)
		7:
			return Vector2(r * 0.5, 0.0)
	return Vector2(r, 0.0)


static func draw_recipe(batch: WeaveBatch, id: StringName, at: Vector2, r: float, t: float,
		a: Color, b: Color) -> void:
	var w := _w(r)
	var s := t * TAU
	var pul := 0.5 + 0.5 * sin(s)
	var hot := _mix(a, Color.WHITE, 0.55)
	match id:
		&"arc_lancer": # beam + arc: one clean line, a thunderous detour
			var n0 := at + Vector2(0.0, -r * 0.4)
			var n1 := at + Vector2(r * 0.62, 0.0)
			var n2 := at + Vector2(0.0, r * 0.4)
			batch.gem(at, r * 2.0, r * 0.16, UP, a)
			_zig(batch, n0, n1, r * 0.14, 3, s, w * 1.3, b)
			_zig(batch, n1, n2, r * 0.14, 3, s + 1.0, w * 1.3, b)
			batch.ring(n0, r * 0.1, w, b)
			batch.ring(n2, r * 0.1, w, b)
			batch.gem(n0.lerp(n1, fposmod(t * 2.0, 1.0)), r * 0.3, r * 0.14, 0.0, hot)
			batch.ring(at + Vector2(0.0, -r * 0.98), r * (0.08 + 0.05 * pul), w, hot)
		&"bone_saw": # beam + pierce: a spinning blade with a lance through the hub
			batch.ring(at, r * 0.7, w * 1.3, _fade(a, 0.8))
			for i in 8:
				var ang := float(i) * TAU / 8.0 + t * TAU / 8.0
				batch.gem(_pt(at, r, ang, 0.86), r * 0.3, r * 0.2, ang + PI * 0.5, a)
			batch.line(at + Vector2(0.0, -r), at + Vector2(0.0, r), w * 1.5, b)
			batch.ring(at, r * 0.14, w, hot)
			batch.gem(at, r * 0.5 + r * 0.1 * pul, r * 0.12, UP, hot)
		&"boomstick": # kinetic + blast: a barrel topped with a detonation
			var c := at + Vector2(0.0, -r * 0.5)
			batch.line(at + Vector2(0.0, r * 0.95), c, w * 2.6, a)
			for i in 8:
				_ray(batch, c, r, float(i) * TAU / 8.0 + t * TAU / 8.0, 0.18, 0.4 + (0.2 if i % 2 == 0 else 0.0),
					w * 1.2, b)
			batch.ring(c, r * (0.2 + 0.08 * pul), w * 1.3, hot)
			var ph := fposmod(t, 1.0)
			batch.gem(at + Vector2(r * 0.4, r * 0.7 - r * 1.2 * ph), r * 0.34, r * 0.12, UP, _fade(b, 1.0 - ph * 0.5))
			batch.line(at + Vector2(r * 0.4, r * 0.7 - r * 1.2 * ph + r * 0.2), at + Vector2(r * 0.4, r * 0.85), w, _fade(b, 0.5))
		&"coilgun": # kinetic + arc: a bullet through a coil, sparks at the muzzle
			batch.line(at + Vector2(-r * 0.5, r), at + Vector2(-r * 0.3, -r * 0.8), w, _fade(a, 0.6))
			batch.line(at + Vector2(r * 0.5, r), at + Vector2(r * 0.3, -r * 0.8), w, _fade(a, 0.6))
			for i in 4:
				batch.ring(at + Vector2(0.0, r * (0.6 - 0.42 * float(i))), r * (0.52 - 0.08 * float(i)), w * 1.2,
					_fade(a, 0.55 + 0.45 * (0.5 + 0.5 * sin(s - float(i) * 1.5))))
			var ph := fposmod(t, 1.0)
			batch.gem(at + Vector2(0.0, r * 0.8 - r * 1.7 * ph), r * 0.5, r * 0.18, UP, hot)
			_zig(batch, at + Vector2(0.0, -r * 0.85), at + Vector2(-r * 0.4, -r * 1.05), r * 0.08, 2, s, w, b)
			_zig(batch, at + Vector2(0.0, -r * 0.85), at + Vector2(r * 0.4, -r * 1.05), r * 0.08, 2, s + 1.0, w, b)
		&"death_blossom": # split + blast: shrapnel petals that bloom into fireworks
			for i in 6:
				var ang := float(i) * TAU / 6.0 + t * TAU / 6.0
				var col := a if i % 2 == 0 else b
				batch.gem(_pt(at, r, ang, 0.4), r * 0.6, r * 0.24, ang, col)
				batch.ring(_pt(at, r, ang, 0.86), r * (0.08 + 0.05 * sin(s + float(i))), w, col)
				_ray(batch, at, r, ang, 0.94, 1.02, w, _fade(col, 0.8))
			batch.ring(at, r * 0.12, w * 1.4, hot)
		&"fork_lightning": # split + arc: one bolt that brought friends
			var fk := at + Vector2(0.0, -r * 0.05)
			_zig(batch, at + Vector2(0.0, r * 0.95), fk, r * 0.16, 3, s, w * 1.5, a)
			for i in 3:
				var ang := UP + (float(i) - 1.0) * 0.75
				var tipp := fk + Vector2(cos(ang), sin(ang)) * r * 0.95
				_zig(batch, fk, tipp, r * 0.12, 2, s + float(i), w * 1.2, b if i != 1 else a)
				batch.gem(tipp, r * 0.28, r * 0.12, ang, hot)
			batch.ring(fk, r * (0.1 + 0.04 * pul), w, hot)
		&"gauss_storm": # pierce + arc: field loops around a spear, conducting crits
			var th1 := atan2(0.8, 0.3)
			var th2 := atan2(0.8, -0.1)
			batch.arc(at + Vector2(r * 0.3, 0.0), r * 0.854, PI - th1, th1 * 2.0, w * 1.2, a)
			batch.arc(at + Vector2(-r * 0.3, 0.0), r * 0.854, -th1, th1 * 2.0, w * 1.2, a)
			batch.arc(at + Vector2(-r * 0.1, 0.0), r * 0.806, PI - th2, th2 * 2.0, w, b)
			batch.arc(at + Vector2(r * 0.1, 0.0), r * 0.806, -th2, th2 * 2.0, w, b)
			batch.gem(at, r * 2.0, r * 0.14, UP, hot)
			batch.ring(at + Vector2(0.0, -r * 0.8), r * (0.1 + 0.05 * pul), w * 1.2, a)
			batch.ring(at + Vector2(0.0, r * 0.8), r * (0.1 + 0.05 * (1.0 - pul)), w * 1.2, b)
			_zig(batch, at + Vector2(-r * 0.3, -r * 0.3), at + Vector2(r * 0.3, r * 0.3), r * 0.1, 3, s, w, _fade(b, 0.9))
		&"harmonic_lance": # wave + beam: a standing sine wound round a lance
			batch.gem(at, r * 2.0, r * 0.18, UP, hot)
			_wave(batch, at + Vector2(0.0, r * 0.95), at + Vector2(0.0, -r * 0.95), r * 0.4, 2.0, 6, s, w * 1.2, a)
			_wave(batch, at + Vector2(0.0, r * 0.95), at + Vector2(0.0, -r * 0.95), r * 0.4, 2.0, 6, s + PI, w * 1.2, b)
			batch.ring(at, r * (0.16 + 0.1 * pul), w, _fade(a, 0.8))
		&"hemo_pulse": # wave + blast: a heartbeat that bursts
			var beat := pow(maxf(0.0, sin(s)), 3.0)
			var base := at + Vector2(0.0, r * 0.1)
			var prev := base + _ecg(0, r, 1.0)
			for i in range(1, 9):
				var q := base + _ecg(i, r, 0.75 + 0.25 * beat)
				batch.line(prev, q, w * 1.4, a)
				prev = q
			batch.gem(at + Vector2(0.0, -r * 0.75), r * 0.4, r * 0.22, UP, b)
			batch.ring(base + Vector2(0.0, -r * 0.4), r * (0.2 + 0.7 * fposmod(t, 1.0)), w, _fade(b, 1.0 - fposmod(t, 1.0)))
			batch.ring(base + Vector2(0.0, -r * 0.4), r * (0.2 + 0.7 * fposmod(t + 0.5, 1.0)), w, _fade(b, (1.0 - fposmod(t + 0.5, 1.0)) * 0.6))
		&"lance_burst": # pierce + blast: one lance in, one crater out
			var tip := at + Vector2(0.0, -r * 0.2)
			batch.gem(at + Vector2(0.0, r * 0.45), r * 1.3, r * 0.2, UP, a)
			for i in 5:
				var ang := UP + (float(i) - 2.0) * 0.6
				_ray(batch, tip, r, ang, 0.1 + 0.04 * pul, 0.55 + (0.2 if i % 2 == 0 else 0.0), w * 1.3, b)
			batch.arc(tip, r * 0.38, 0.0, PI, w * 1.2, _fade(b, 0.8))
			batch.ring(tip, r * (0.1 + 0.2 * fposmod(t, 1.0)), w, _fade(hot, 1.0 - fposmod(t, 1.0)))
			batch.gem(tip + Vector2(-r * 0.55, r * 0.1), r * 0.26, r * 0.1, PI + 0.4, _fade(a, 0.8))
			batch.gem(tip + Vector2(r * 0.55, r * 0.1), r * 0.26, r * 0.1, -0.4, _fade(a, 0.8))
		&"maelstrom": # wave + wave: two arms of one whirlpool
			for i in 4:
				var rad := r * (0.28 + 0.2 * float(i))
				var wd := w * (1.6 - 0.2 * float(i))
				batch.arc(at, rad, -s + float(i) * 0.9, 1.1, wd, a)
				batch.arc(at, rad, -s + float(i) * 0.9 + PI, 1.1, wd, b)
			batch.ring(at, r * 0.12, w * 1.4, hot)
			batch.gem(at, r * 0.5, r * 0.1, -s, _fade(hot, 0.8))
			batch.gem(at, r * 0.5, r * 0.1, -s + PI * 0.5, _fade(hot, 0.8))
		&"needle_storm": # kinetic + pierce: a slanted hail of lances
			for i in 6:
				var ph := fposmod(t + float(i) * 0.37, 1.0)
				var ln := r * (0.55 + 0.12 * float(i % 3))
				var head := at + Vector2(r * (-0.75 + 0.3 * float(i)) + r * 0.3 * ph, -r * 0.9 + r * 1.8 * ph)
				var back := head - Vector2(0.25, 1.0).normalized() * ln
				var fd := sin(PI * ph)
				batch.line(back, head, w * 0.8, _fade(a if i % 2 == 0 else b, fd * 0.6))
				batch.gem(head, ln * 0.45, ln * 0.14, atan2(1.0, 0.25), _fade(hot, fd))
		&"omega_shotty": # pierce + blast + arc: omega, lance, burst and bolt
			var c := at + Vector2(0.0, -r * 0.15)
			var e1 := _pt(c, r, DOWN + 0.6, 0.66)
			var e2 := _pt(c, r, DOWN - 0.6, 0.66)
			batch.arc(c, r * 0.66, DOWN + 0.6, TAU - 1.2, w * 1.6, a)
			batch.line(e1, e1 + Vector2(-r * 0.35, 0.0), w * 1.6, a)
			batch.line(e2, e2 + Vector2(r * 0.35, 0.0), w * 1.6, a)
			batch.gem(c, r * 1.1, r * 0.16, UP, hot)
			for i in 4:
				_ray(batch, c, r, float(i) * PI * 0.5 + PI * 0.25 + t * PI * 0.5, 0.12, 0.34, w, b)
			_zig(batch, c + Vector2(-r * 0.3, r * 0.5), c + Vector2(r * 0.3, r * 0.5), r * 0.08, 4, s, w, b)
			batch.ring(c, r * (0.1 + 0.04 * pul), w, hot)
		&"overcurrent": # arc + arc: two bolts feeding each other
			_zig(batch, at + Vector2(-r * 0.3, r * 0.95), at + Vector2(-r * 0.3, -r * 0.95), r * 0.2, 5, s, w * 1.4, a)
			_zig(batch, at + Vector2(r * 0.3, -r * 0.95), at + Vector2(r * 0.3, r * 0.95), r * 0.2, 5, -s + 1.5, w * 1.4, b)
			batch.arc(at, r * 0.98, s, 1.2, w, _fade(a, 0.7))
			batch.arc(at, r * 0.98, s + PI, 1.2, w, _fade(b, 0.7))
			batch.ring(at + Vector2(0.0, -r * 0.95), r * (0.09 + 0.05 * pul), w, hot)
			batch.ring(at + Vector2(0.0, r * 0.95), r * (0.09 + 0.05 * (1.0 - pul)), w, hot)
		&"pew_pew_protocol": # kinetic + split + beam + blast: four icons in one targeting frame
			for i in 4:
				batch.arc(at, r * 1.0, float(i) * PI * 0.5 + PI * 0.1 + t * PI * 0.5, PI * 0.3, w * 1.3, a)
			batch.gem(at + Vector2(0.0, -r * 0.5), r * 0.6, r * 0.14, UP, b)
			batch.line(at + Vector2(r * 0.25, 0.0), at + Vector2(r * 0.7, -r * 0.25), w, a)
			batch.line(at + Vector2(r * 0.25, 0.0), at + Vector2(r * 0.75, 0.0), w, a)
			batch.line(at + Vector2(r * 0.25, 0.0), at + Vector2(r * 0.7, r * 0.25), w, a)
			for i in 4:
				_ray(batch, at + Vector2(0.0, r * 0.5), r, float(i) * PI * 0.5 + PI * 0.25, 0.08, 0.26, w, b)
			batch.ring(at + Vector2(-r * 0.55, 0.0), r * 0.1, w, a)
			batch.line(at + Vector2(-r * 0.45, 0.0), at + Vector2(-r * 0.15, 0.0), w, _fade(a, 0.7))
			batch.ring(at, r * (0.08 + 0.04 * pul), w * 1.2, hot)
		&"prism_cannon": # beam + split: a lance enters a prism, a spectrum leaves
			var pa := at + Vector2(0.0, -r * 0.6)
			var pb := at + Vector2(-r * 0.5, r * 0.3)
			var pc := at + Vector2(r * 0.5, r * 0.3)
			batch.line(pa, pb, w * 1.3, a)
			batch.line(pb, pc, w * 1.3, a)
			batch.line(pc, pa, w * 1.3, a)
			batch.gem(at + Vector2(-r * 0.62, -r * 0.15), r * 0.75, r * 0.14, 0.0, hot)
			var ex := at + Vector2(r * 0.25, -r * 0.15)
			for i in 5:
				var ang := (float(i) - 2.0) * 0.26
				var k := float(i) / 4.0
				batch.line(ex, ex + Vector2(cos(ang), sin(ang)) * r * (0.75 + 0.06 * sin(s + float(i))), w * 1.2,
					_mix(a, b, k))
			batch.ring(ex, r * (0.07 + 0.03 * pul), w, hot)
		&"rail_of_god": # pierce + pierce: two rails, one verdict
			batch.gem(at + Vector2(-r * 0.12, 0.0), r * 2.0, r * 0.1, UP, a)
			batch.gem(at + Vector2(r * 0.12, 0.0), r * 2.0, r * 0.1, UP, b)
			batch.line(at + Vector2(-r * 0.5, -r * 0.3), at + Vector2(r * 0.5, -r * 0.3), w * 1.6, hot)
			var halo := at + Vector2(0.0, -r * 0.8)
			batch.ring(halo, r * (0.26 + 0.03 * pul), w * 1.3, hot)
			for i in 6:
				_ray(batch, halo, r, float(i) * TAU / 6.0 + t * TAU / 6.0, 0.4, 0.5 + 0.12 * (1.0 if i % 2 == 0 else 0.0), w, _fade(a, 0.8))
		&"railstorm": # pierce + split: a rail shedding a hail of slugs
			batch.gem(at, r * 2.0, r * 0.16, UP, hot)
			for i in 6:
				var ph := fposmod(t + float(i) / 6.0, 1.0)
				var side := 1.0 if i % 2 == 0 else -1.0
				var ang := DOWN - side * 0.35
				var head := at + Vector2(side * r * (0.12 + 0.9 * ph), -r * 0.8 + r * (0.6 + 0.04 * float(i)) * ph * 2.0)
				var fd := sin(PI * ph)
				batch.line(head - Vector2(cos(ang), sin(ang)) * r * 0.3, head, w, _fade(a if i % 2 == 0 else b, fd * 0.6))
				batch.gem(head, r * 0.22, r * 0.1, ang, _fade(b, fd))
		&"red_tide": # kinetic + wave: a crimson swell throwing tracers
			for i in 3:
				var y := r * (-0.4 + 0.4 * float(i))
				_wave(batch, at + Vector2(-r, y), at + Vector2(r, y), r * 0.2, 1.5, 4, -s + float(i) * 0.9,
					w * (1.5 - 0.2 * float(i)), a if i < 2 else b)
			for i in 3:
				var k := fposmod(t + float(i) / 3.0, 1.0)
				var x := -r + 2.0 * r * k
				batch.gem(at + Vector2(x, r * -0.4 + r * 0.2 * sin(-s + k * 1.5 * TAU) - r * 0.25), r * 0.3, r * 0.12,
					UP + 0.4, _mix(b, Color.WHITE, 0.4))
		&"ricochet_reactor": # kinetic + kinetic: a tracer bouncing round a reactor
			for i in 6:
				var ang := float(i) * PI / 3.0
				batch.line(_pt(at, r, ang, 0.9), _pt(at, r, ang + PI / 3.0, 0.9), w * 1.3, a)
			var q0 := at + Vector2(-r * 0.7, r * 0.3)
			var q1 := at + Vector2(-r * 0.1, -r * 0.78)
			var q2 := at + Vector2(r * 0.6, r * 0.4)
			var q3 := at + Vector2(r * 0.15, r * 0.78)
			var q4 := at + Vector2(-r * 0.35, -r * 0.2)
			batch.line(q0, q1, w, b)
			batch.line(q1, q2, w, b)
			batch.line(q2, q3, w, b)
			batch.line(q3, q4, w, b)
			batch.ring(q1, r * (0.06 + 0.06 * pul), w, hot)
			batch.ring(q3, r * (0.06 + 0.06 * (1.0 - pul)), w, hot)
			batch.gem(at, r * 0.4, r * 0.2, s, hot)
		&"shotty_pew_pew": # kinetic + split: the title drop, five pellets
			var pivot := at + Vector2(0.0, r * 0.8)
			batch.ring(pivot, r * (0.1 + 0.04 * pul), w * 1.3, hot)
			for i in 5:
				var ang := UP + (float(i) - 2.0) * 0.3
				var ph := fposmod(t + float(i) * 0.2, 1.0)
				var head := pivot + Vector2(cos(ang), sin(ang)) * r * (0.35 + 1.15 * ph)
				var col := a if i % 2 == 0 else b
				batch.line(pivot + Vector2(cos(ang), sin(ang)) * r * 0.2 * ph, head, w, _fade(col, 0.5))
				batch.gem(head, r * 0.3, r * 0.15, ang, _fade(col, 1.0 - ph * 0.5))
			batch.gem(pivot, r * 0.5, r * 0.2, UP, _fade(a, 0.6 + 0.4 * pul))
		&"shrapnel_tide": # split + wave: splinters riding a swell
			var amp := r * 0.25
			_wave(batch, at + Vector2(-r, r * 0.2), at + Vector2(r, r * 0.2), amp, 1.5, 6, -s, w * 1.4, a)
			for i in 4:
				var k := (0.12 + 0.25 * float(i))
				var wy := amp * sin(-s + k * 1.5 * TAU)
				batch.gem(at + Vector2(-r + 2.0 * r * k, r * 0.2 + wy - r * 0.35), r * 0.4, r * 0.18, UP + 0.3 * sin(s + float(i)),
					b if i % 2 == 0 else hot)
			for i in 2:
				var ph := fposmod(t + float(i) * 0.5, 1.0)
				batch.gem(at + Vector2(r * (-0.5 + 0.9 * float(i)), r * 0.45 + r * 0.45 * ph), r * 0.22, r * 0.1, DOWN, _fade(b, 1.0 - ph))
		&"singularity": # wave + beam + blast: a ring of light eating inward
			var pull := fposmod(t, 1.0)
			batch.ring(at, r * 0.95, w * 1.6, _fade(a, 0.8))
			batch.ring(at, r * (1.0 - 0.4 * pull), w, _fade(b, 1.0 - pull))
			for i in 8:
				var ang := float(i) * TAU / 8.0 + t * TAU / 8.0
				batch.gem(_pt(at, r, ang, 0.7), r * 0.55, r * 0.12, ang, a if i % 2 == 0 else hot)
			batch.ring(at, r * 0.16, w * 2.0, b)
			batch.gem(at, r * 0.5, r * 0.1, s, hot)
			batch.gem(at, r * 0.5, r * 0.1, s + PI * 0.5, hot)
		&"solar_flare": # beam + blast: lances ending in a sunburst, a prominence arcing off
			batch.ring(at, r * (0.34 + 0.03 * pul), w * 1.8, a)
			for i in 4:
				var ang := float(i) * PI * 0.5 + t * PI * 0.5
				batch.gem(_pt(at, r, ang, 0.72), r * 0.9, r * 0.14, ang, hot)
				batch.gem(_pt(at, r, ang + PI * 0.25, 0.58), r * 0.5, r * 0.12, ang + PI * 0.25, _fade(a, 0.85))
			batch.arc(_pt(at, r, s * 0.25 + 0.6, 0.52), r * 0.26, s * 0.25 - 0.6, PI * 1.2, w * 1.3, b)
			batch.arc(_pt(at, r, s * 0.25 + 0.6, 0.52), r * 0.14, s * 0.25 - 0.4, PI * 1.0, w, _fade(b, 0.8))
			batch.ring(at, r * 0.16, w, hot)
		&"sonic_spear": # pierce + wave: a spear trailing its shock cone
			for i in 3:
				var ph := fposmod(t + float(i) / 3.0, 1.0)
				var c := at + Vector2(0.0, -r * 0.2 + r * 0.45 * ph)
				var rad := r * (0.15 + 0.65 * ph)
				batch.arc(c, rad, PI - 0.45, 0.9, w * 1.2, _fade(b, 1.0 - ph))
				batch.arc(c, rad, -0.45, 0.9, w * 1.2, _fade(b, 1.0 - ph))
			batch.gem(at + Vector2(0.0, -r * 0.1), r * 1.6, r * 0.2, UP, a)
			batch.ring(at + Vector2(0.0, -r * 0.9), r * (0.07 + 0.04 * pul), w, hot)
		&"static_rain": # split + split: a downpour of shards that keeps splitting
			for i in 8:
				var ph := fposmod(t + float(i) * 0.375, 1.0)
				var x := r * (-0.85 + 0.24 * float(i))
				var ln := r * (0.35 + 0.1 * float(i % 3))
				var head := at + Vector2(x + r * 0.12 * ph, -r * 0.9 + r * 1.7 * ph)
				var col := a if i % 2 == 0 else b
				batch.line(head - Vector2(r * 0.06, ln), head, w, _fade(col, sin(PI * ph)))
			for i in 4:
				var ph := fposmod(t + float(i) * 0.25, 1.0)
				var cx := at + Vector2(r * (-0.7 + 0.45 * float(i)), r * 0.85)
				batch.gem(cx + Vector2(-r * 0.12 * ph, -r * 0.2 * ph), r * 0.24, r * 0.1, PI + 0.9, _fade(hot, 1.0 - ph))
		&"supernova": # blast + blast: two kinds of explosive, no restraint
			for i in 6:
				var ang := float(i) * TAU / 6.0 + t * TAU / 6.0
				batch.gem(_pt(at, r, ang, 0.62), r * 0.9, r * 0.2, ang, a)
				_ray(batch, at, r, ang + PI / 6.0, 0.4, 0.8 + 0.12 * sin(s + float(i)), w * 1.3, b)
			batch.ring(at, r * (0.5 + 0.5 * fposmod(t, 1.0)), w * 1.2, _fade(b, 1.0 - fposmod(t, 1.0)))
			batch.ring(at, r * (0.5 + 0.5 * fposmod(t + 0.5, 1.0)), w, _fade(a, 1.0 - fposmod(t + 0.5, 1.0)))
			batch.ring(at, r * 0.18 * (0.9 + 0.2 * pul), w * 2.0, hot)
			batch.gem(at, r * 0.5, r * 0.5, 0.0, hot)
		&"thunderclap": # blast + arc: bolt, burst, and the two shock fronts that clap
			var hit := at + Vector2(0.0, r * 0.3)
			var cl := r * (0.7 - 0.25 * pul)
			_zig(batch, at + Vector2(r * 0.1, -r), hit, r * 0.2, 5, s, w * 1.5, a)
			batch.arc(hit + Vector2(-cl, 0.0), r * 0.6, PI - 0.7, 1.4, w * 1.4, b)
			batch.arc(hit + Vector2(cl, 0.0), r * 0.6, -0.7, 1.4, w * 1.4, b)
			batch.ring(hit, r * (0.1 + 0.2 * fposmod(t, 1.0)), w, _fade(hot, 1.0 - fposmod(t, 1.0)))
			for i in 4:
				var ang := float(i) * PI * 0.5 + PI * 0.25
				batch.gem(_pt(hit, r, ang, 0.3), r * 0.3, r * 0.12, ang, _fade(a, 0.9))
		&"tidal_shock": # wave + arc: a swell throwing bolts off its crests
			var amp := r * 0.22
			_wave(batch, at + Vector2(-r, r * 0.35), at + Vector2(r, r * 0.35), amp, 2.0, 8, -s, w * 1.4, a)
			for i in 2:
				var k := 0.25 + 0.5 * float(i)
				var ph := -s + k * 2.0 * TAU
				var crest := clampf(-sin(ph), 0.0, 1.0)
				var base := at + Vector2(-r + 2.0 * r * k, r * 0.35 + amp * sin(ph))
				_zig(batch, base, base + Vector2(r * 0.1, -r * 0.95), r * 0.16, 3, s + float(i) * 2.0, w * 1.3,
					_fade(b, 0.35 + 0.65 * crest))
				batch.ring(base + Vector2(r * 0.1, -r * 0.95), r * 0.08, w, _fade(hot, 0.35 + 0.65 * crest))
			_wave(batch, at + Vector2(-r, r * 0.7), at + Vector2(r, r * 0.7), amp * 0.7, 2.0, 6, -s + 1.5, w, _fade(a, 0.5))
		&"twin_sun": # beam + beam: a binary pair circling one horizon
			var p1 := at + Vector2(cos(s) * r * 0.55, sin(s) * r * 0.15 - r * 0.1)
			var p2 := at + Vector2(-cos(s) * r * 0.55, -sin(s) * r * 0.15 - r * 0.1)
			batch.line(at + Vector2(-r, r * 0.7), at + Vector2(r, r * 0.7), w * 1.3, _fade(hot, 0.7))
			batch.line(p1, p2, w, _fade(_mix(a, b, 0.5), 0.6))
			batch.ring(p1, r * 0.26, w * 1.6, a)
			batch.ring(p1, r * 0.1, w, hot)
			batch.ring(p2, r * 0.2, w * 1.6, b)
			batch.ring(p2, r * 0.07, w, hot)
			batch.gem(p1 + Vector2(0.0, -r * 0.5), r * 0.8, r * 0.14, UP, a)
			batch.gem(p2 + Vector2(0.0, -r * 0.45), r * 0.7, r * 0.12, UP, b)
			batch.arc(at + Vector2(0.0, -r * 0.1), r * 0.62, s + PI, 1.0, w, _fade(hot, 0.4))
