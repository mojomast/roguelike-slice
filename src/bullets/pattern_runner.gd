class_name PatternRunner
extends RefCounted
## Turns one PatternDef volley into bullets. Pure apart from the field, so
## patterns are unit-testable without a scene.


## Spawns one volley and returns how many bullets were created.
## `spin` is the accumulated heading offset (spirals), in degrees.
static func fire(pattern: PatternDef, field: BulletField, team: int, origin: Vector2,
		target: Vector2, spin: float = 0.0, rank: float = 0.0, speed_mult: float = 1.0,
		rng: SeededRng = null) -> int:
	if pattern == null or pattern.bullet == null or field == null:
		return 0
	if pattern.uses_generator():
		return _fire_generated(pattern, field, team, origin, target, spin, rank, speed_mult)
	var headings := headings_for(pattern, origin, target, spin, rank, rng)
	var speed := pattern.speed_at_rank(rank) * speed_mult
	var spawn_origin := origin + pattern.offset
	var spawned := 0
	for i in headings.size():
		var dir := Vector2.from_angle(deg_to_rad(headings[i]))
		var v := dir * (speed + pattern.speed_step * i * speed_mult)
		var bullet_origin := spawn_origin
		if pattern.shape == PatternDef.Shape.WALL:
			bullet_origin += _wall_offset(pattern, i, headings[i], rank)
		if field.spawn(pattern.bullet, bullet_origin, v, team):
			spawned += 1
	return spawned


## Headings in degrees for one volley.
static func headings_for(pattern: PatternDef, origin: Vector2, target: Vector2, spin: float,
		rank: float, rng: SeededRng = null) -> PackedFloat32Array:
	var base := pattern.angle_deg
	if pattern.aimed:
		base = rad_to_deg((target - origin - pattern.offset).angle())
	base += spin
	var n := pattern.bullets_at_rank(rank)
	var out := PackedFloat32Array()
	match pattern.shape:
		PatternDef.Shape.SINGLE:
			for i in n:
				out.append(base)
		PatternDef.Shape.FAN:
			if n == 1:
				out.append(base)
			else:
				for i in n:
					out.append(base - pattern.spread_deg * 0.5 + pattern.spread_deg * i / (n - 1))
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
		target: Vector2, spin: float, rank: float, speed_mult: float) -> int:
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
		if field.queue_spawn(pattern.bullet, spawn_origin, velocity, team, delay):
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
