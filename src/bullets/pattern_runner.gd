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
	var headings := headings_for(pattern, origin, target, spin, rank, rng)
	var speed := pattern.speed_at_rank(rank) * speed_mult
	var spawned := 0
	for i in headings.size():
		var dir := Vector2.from_angle(deg_to_rad(headings[i]))
		var v := dir * (speed + pattern.speed_step * i * speed_mult)
		if field.spawn(pattern.bullet, origin + pattern.offset, v, team):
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
	return out
