class_name WeaveStrokes
extends RefCounted
## Shot silhouettes are constructed in velocity space. The same ink and
## deformation field run through the head, wake and contact filaments.


static func dart(batch: WeaveBatch, look: WeaveLook, at: Vector2, angle: float,
		size: float = 1.0, woven: bool = true) -> void:
	var d := Vector2.from_angle(angle)
	var n := d.orthogonal()
	var length := look.length * size
	var width := size * (12.0 + look.teeth)
	var a := look.head
	var b := look.tail
	var phase := batch.clock * 5.0
	if woven:
		if &"phase" in look.motions:
			a.a = 0.52 + 0.2 * sin(phase)
		if &"beam" in look.shapes:
			length *= 1.55
			width *= 0.67
		if &"mine" in look.shapes:
			width *= 1.6
			length *= 0.7
	var root := at - d * length * 0.33
	batch.core(root, angle, length, width, look.elements, a, b)
	# Reserve half the batch for impacts. Leave enough room for one core
	# per remaining shot (including base rounds and missile fragments).
	if batch.count >= WeaveBatch.CAP / 2 - 160:
		return
	# Gun-specific vanes stay outside the skinned projectile.
	if not woven:
		var fin := Vector2.from_angle(angle + look.fan) * (3.0 + look.teeth)
		batch.line(root, root - fin, 1.4, look.spark)
		batch.line(root, root - fin.bounce(n), 1.4, b)
		return
	var r := 9.0 * size
	# Preserve every head even when the pool is full of recursive children.
	# Drop only the secondary flourishes on those small fragments.
	if not batch.detail and size < 0.9:
		batch.gem(root - d * r, r * 1.7, 2.4, angle, b)
		return
	for shape in look.shapes:
		match shape:
			&"spread":
				batch.gem(root + n * r * 0.56, r * 1.7, 2.4, angle - 0.4, b)
				batch.gem(root - n * r * 0.56, r * 1.7, 2.4, angle + 0.4, b)
			&"burst":
				batch.gem(root - d * r * 1.9, r, 4, angle, b)
				batch.gem(root - d * r * 2.8, r * 0.65, 3, angle, a)
			&"orbit":
				batch.arc(root, r, phase, 4.8, 1.7, b)
				batch.gem(root + Vector2.from_angle(phase) * r, 7, 4, phase, a)
			&"mine":
				for i in 3:
					batch.arc(root, r * 1.28, -phase + i * TAU / 3.0, 1.62, 2.4, b)
			&"boomerang":
				batch.line(at, root + n * r * 1.36, 3, b)
				batch.line(at, root - n * r * 1.36, 3, a)
			&"helix":
				for i in 4:
					var off := n * r * sin(phase + i * 1.3)
					batch.gem(root - d * i * 6.0 + off, 9, 3, angle, a if i % 2 else b)
			&"wave":
				batch.arc(root, r * 1.4, angle - 1.2, 2.4, 2.5, b)
				batch.arc(root, r * 0.8, angle - 1.0, 2.0, 1.5, a)
	for motion in look.motions:
		match motion:
			&"pierce":
				batch.line(at + d * r, root - d * length, 1.7, look.spark)
			&"bounce":
				batch.gem(root - d * r, 11, 3, angle + 0.8, a)
				batch.gem(root - d * r * 1.8, 11, 3, angle - 0.8, b)
			&"homing":
				batch.arc(root - d * r, r, angle + 0.4, PI, 1.8, b)
			&"split":
				batch.gem(root - d * r + n * r, 11, 4, angle - 0.7, b)
				batch.gem(root - d * r - n * r, 11, 4, angle + 0.7, a)
			&"chain":
				link(batch, look, root - d * r * 2.6, root, 0.7)
			&"return":
				batch.arc(root - d * r, r * 0.75, angle + 0.5, TAU - 1.0, 2, a)
			&"phase":
				batch.line(root + n * r, at + n * r * 0.6, 1.2, b)
				batch.line(root - n * r, at - n * r * 0.6, 1.2, b)
			&"fork":
				batch.line(root, at + d * r + n * r, 2.2, b)
				batch.line(root, at + d * r - n * r, 2.2, b)
	if batch.detail and look.elements:
		mote(batch, look, root - d * length * 0.55, angle, 0, fposmod(phase, 1.0), 0.8)


static func link(batch: WeaveBatch, look: WeaveLook, from: Vector2, to: Vector2, alpha: float) -> void:
	var v := to - from
	var n := v.normalized().orthogonal()
	var a := Color(look.head, alpha)
	var b := Color(look.tail, alpha)
	var icy := (look.elements & WeaveLook.FREEZE) != 0
	var electric := (look.elements & WeaveLook.SHOCK) != 0
	var steps := clampi(ceili(v.length() / 16.0), 3, 12 if batch.detail else 4)
	var prev := from
	for i in range(1, steps + 1):
		var u := float(i) / steps
		var next := from + v * u
		if i != steps:
			if electric:
				next += n * sin(i * 7.9 + floor(batch.clock * 12.0)) * 8.0
			elif not icy:
				next += n * sin(u * TAU + batch.clock * 5.0) * 4.0
			if icy:
				batch.gem(next, 14, 5, v.angle() + 0.9, b)
		batch.line(prev, next, 3.7 if icy else 2.0, a if i % 2 else b)
		prev = next


static func mote(batch: WeaveBatch, look: WeaveLook, at: Vector2, angle: float,
		i: int, t: float, alpha: float) -> void:
	var c := Color(look.spark if i % 3 == 2 else (look.head if i % 3 else look.tail), alpha)
	var mask := look.elements
	if mask & WeaveLook.VOID:
		batch.arc(at, 3.8, angle + t * 3.0, 4.3, 1.6, c)
	elif mask & WeaveLook.FREEZE:
		batch.gem(at, 15.0, 5.0, angle, c)
	elif mask & WeaveLook.BURN:
		batch.core(at + Vector2(0, -18 * t * t), angle - t, 15, 10, mask, c, look.tail)
	elif mask & WeaveLook.SHOCK:
		batch.line(at, at + Vector2.from_angle(angle + sin(i * 1.7)) * 9, 1.5, c)
	elif mask & WeaveLook.POISON or (mask & WeaveLook.BLEED and Settings.instance().gore_intensity > 0):
		var drip := (mask & WeaveLook.POISON) != 0
		batch.core(at + Vector2(0, 20 * t * t), PI / 2 if drip else angle, 12, 8 if drip else 5, mask, c, look.tail)
	else:
		batch.gem(at, 10, 2, angle, c)
