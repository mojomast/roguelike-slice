class_name PatternRunner
extends RefCounted
## Turns one PatternDef volley into bullets. Pure apart from the field, so
## patterns are unit-testable without a scene.


## Spawns one volley and returns how many bullets were created.
## `spin` is the accumulated heading offset (spirals), in degrees.
static func fire(pattern: PatternDef, field: BulletField, team: int, origin: Vector2,
		target: Vector2, spin: float = 0.0, rank: float = 0.0, speed_mult: float = 1.0,
		rng: SeededRng = null, cause: Dictionary = {}) -> int:
	if pattern == null or pattern.bullet == null or field == null:
		return 0
	if pattern.uses_generator():
		if pattern.aimed and pattern.lock_aim:
			spin = 0.0
		return _fire_generated(pattern, field, team, origin, target, spin, rank, speed_mult, cause)
	var headings := headings_for(pattern, origin, target, spin, rank, rng)
	var speed := pattern.speed_at_rank(rank) * speed_mult
	var spawn_origin := origin + pattern.offset
	var spawned := 0
	for i in headings.size():
		var dir := Vector2.from_angle(deg_to_rad(headings[i]))
		var shot_speed := speed + pattern.speed_step * i * speed_mult
		if pattern.shape == PatternDef.Shape.RING and pattern.petals > 0:
			# Sample in local space so spin turns the entire flower, tips included.
			shot_speed *= 0.8 + 0.2 * cos(TAU * pattern.petals * i / headings.size())
		var bullet := pattern.bullet
		if pattern.accent != null and i % maxi(1, pattern.accent_stride) == 0:
			bullet = pattern.accent
			shot_speed *= pattern.accent_speed
		var bullet_origin := spawn_origin
		if pattern.shape == PatternDef.Shape.WALL:
			bullet_origin += _wall_offset(pattern, i, headings[i], rank)
		var accepted := field.spawn(bullet, bullet_origin, dir * shot_speed, team) if cause.is_empty() \
			else field.spawn_attributed(bullet, bullet_origin, dir * shot_speed, team, -1.0, cause)
		if accepted:
			spawned += 1
	return spawned


## Headings in degrees for one volley.
static func headings_for(pattern: PatternDef, origin: Vector2, target: Vector2, spin: float,
		rank: float, rng: SeededRng = null) -> PackedFloat32Array:
	var base := pattern.angle_deg
	if pattern.aimed:
		base = rad_to_deg((target - origin - pattern.offset).angle())
		if pattern.lock_aim:
			spin = 0.0
	var swing := 0.0
	if pattern.shape == PatternDef.Shape.FAN and pattern.sweep_deg > 0.0:
		swing = pattern.sweep_deg * sin(deg_to_rad(spin))
	else:
		base += spin
	var n := pattern.bullets_at_rank(rank)
	var out := PackedFloat32Array()
	match pattern.shape:
		PatternDef.Shape.SINGLE:
			for i in n:
				out.append(base)
		PatternDef.Shape.FAN:
			if pattern.opening_deg > 0.0 and n >= 2:
				return _split_fan(pattern, base, swing, n)
			if n == 1:
				out.append(base + swing)
			else:
				for i in n:
					var lane := base - pattern.spread_deg * 0.5 + pattern.spread_deg * i / (n - 1)
					out.append(lane - swing if pattern.braid and i % 2 == 1 else lane + swing)
		PatternDef.Shape.RING:
			for i in n:
				out.append(base + 360.0 * i / n)
		PatternDef.Shape.RANDOM_SPREAD:
			for i in n:
				var r := rng.randf() if rng else 0.5
				out.append(base + (r - 0.5) * pattern.spread_deg)
		PatternDef.Shape.WALL:
			for i in n:
				if i != pattern.gap_index:
					out.append(base)
		PatternDef.Shape.ARMS:
			var arms := maxi(1, pattern.arm_count)
			for i in n:
				out.append(base + 360.0 * (i % arms) / arms)
		PatternDef.Shape.GENERATED:
			for shot in _generated_shots(pattern, deg_to_rad(spin)):
				var entry: Dictionary = shot
				out.append(rad_to_deg(float(entry["angle"])))
	return out


## A single-shot bank hugs the opening. Odd counts put the spare on the far bank.
static func _split_fan(pattern: PatternDef, base: float, swing: float, n: int) -> PackedFloat32Array:
	var edge := pattern.spread_deg * 0.5
	var gap := minf(edge, pattern.opening_deg * 0.5)
	var center := base + clampf(swing, gap - edge, edge - gap)
	var split := floori(n * 0.5)
	var out := PackedFloat32Array()
	for i in split:
		var t := float(split - 1 - i) / maxi(1, split - 1)
		out.append(lerpf(center - gap, base - edge, t))
	for i in n - split:
		var t := float(i) / maxi(1, n - split - 1)
		out.append(lerpf(center + gap, base + edge, t))
	return out


static func _wall_offset(pattern: PatternDef, index: int, heading: float, rank: float) -> Vector2:
	var n := pattern.bullets_at_rank(rank)
	if n == 1:
		return Vector2.ZERO
	var slot := index
	if pattern.gap_index >= 0 and pattern.gap_index < n and index >= pattern.gap_index:
		slot += 1
	var distance := pattern.wall_width * (float(slot) / float(n - 1) - 0.5)
	return Vector2.from_angle(deg_to_rad(heading + 90.0)) * distance


## PatternGenerators shots, aimed or rotated, with per-shot speed and delay.
static func _fire_generated(pattern: PatternDef, field: BulletField, team: int, origin: Vector2,
		target: Vector2, spin: float, rank: float, speed_mult: float, cause: Dictionary = {}) -> int:
	var extra := deg_to_rad(spin)
	if pattern.aimed:
		extra += (target - origin - pattern.offset).angle()
	elif pattern.angle_deg != 0.0:
		extra += deg_to_rad(pattern.angle_deg)
	var ring := pattern.generator == &"ring_with_gap"
	var shots := _generated_shots(pattern, extra if ring else 0.0)
	var rank_scale := 1.0 + pattern.rank_speed * rank
	var spawn_origin := origin + pattern.offset
	var spawned := 0
	for shot in shots:
		var entry: Dictionary = shot
		var angle := float(entry["angle"])
		if not ring:
			angle += extra
		var speed := float(entry["speed"]) * speed_mult * rank_scale
		var delay := float(entry["delay"])
		var velocity := Vector2.from_angle(angle) * speed
		var accepted := field.queue_spawn(pattern.bullet, spawn_origin, velocity, team, delay) \
			if cause.is_empty() else field.queue_spawn_attributed(pattern.bullet,
				spawn_origin, velocity, team, delay, cause)
		if accepted:
			spawned += 1
	return spawned


static func _generated_shots(pattern: PatternDef, ring_rotate: float) -> Array[Dictionary]:
	var kind := String(pattern.generator)
	var count := pattern.count
	var speed := pattern.speed
	match kind:
		"spiral":
			return PatternGenerators.spiral(count, pattern.generator_a, speed, pattern.generator_b)
		"rose":
			return PatternGenerators.rose(maxi(int(pattern.generator_a), 1), count, speed)
		"lissajous":
			return PatternGenerators.lissajous(maxi(int(pattern.generator_a), 1),
				maxi(int(pattern.generator_b), 1), count, speed)
		"fan_with_gap":
			return PatternGenerators.fan_with_gap(count, pattern.generator_a, pattern.generator_b,
				pattern.generator_c, speed)
		"ring_with_gap":
			return PatternGenerators.ring_with_gap(count, int(pattern.generator_a),
				int(pattern.generator_b), speed, ring_rotate)
		"sine_column":
			return PatternGenerators.sine_column(count, pattern.generator_a, speed, pattern.generator_b)
		_:
			var empty: Array[Dictionary] = []
			return empty
