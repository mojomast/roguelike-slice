extends GutTest
## BHV-2: standalone enemy state machines. Each `step(ctx, dt)` returns
## `{velocity, fire, done}` and is deterministic given the same context and
## dt sequence.

const DT := 1.0 / 60.0


class Ctx extends RefCounted:
	var position := Vector2.ZERO
	var player_pos := Vector2.ZERO
	var bounds := Rect2(0.0, 0.0, 1280.0, 720.0)
	var hp_ratio := 1.0
	var retreat_pos := Vector2.ZERO

	func _init(at: Vector2, player: Vector2) -> void:
		position = at
		player_pos = player
		retreat_pos = at


func _ctx(at: Vector2, player: Vector2) -> Ctx:
	return Ctx.new(at, player)


func test_sniper_orbit_keeps_distance() -> void:
	var radius := 180.0
	var behavior := SniperOrbitBehavior.new(radius, 3.0, 1.5)
	var ctx := _ctx(Vector2(500, 300), Vector2(300, 300))
	var fires := 0
	var max_error := 0.0
	var traveled := 0.0
	var previous := ctx.position

	for i in int(9.0 / DT):
		var result: Dictionary = behavior.step(ctx, DT)
		var velocity: Vector2 = result["velocity"]
		ctx.position += velocity * DT
		traveled += ctx.position.distance_to(previous)
		previous = ctx.position
		max_error = maxf(max_error, absf(ctx.position.distance_to(ctx.player_pos) - radius))
		if bool(result["fire"]):
			fires += 1
		assert_false(bool(result["done"]), "the sniper orbit never finishes on its own")

	assert_lt(max_error, 0.05, "it holds the preferred radius every tick")
	assert_almost_eq(ctx.position.distance_to(ctx.player_pos), radius, 0.05)
	assert_gt(traveled, radius * 2.0, "it actually circles the player")
	assert_gte(fires, 5, "over 9 s it fires at least five shots")
	assert_lte(fires, 6, "and no more than six at a 1.5 s interval")


func test_curve_dive_reaches_target() -> void:
	var target := Vector2(320, 560)
	var behavior := CurveDiveBehavior.new(1.2, Vector2(-120, -200))
	var ctx := _ctx(Vector2(1100, 120), target)

	for i in int(1.2 / DT) + 2:
		var result: Dictionary = behavior.step(ctx, DT)
		ctx.position += (result["velocity"] as Vector2) * DT
		assert_false(bool(result["done"]), "the dive stays inside bounds")

	assert_almost_eq(ctx.position.distance_to(target), 0.0, 0.01,
		"the curve ends exactly on the captured player position")

	# The target is frozen at spawn time; moving the player later must not
	# bend the already-planned curve.
	var moved_player := Vector2(80, 100)
	ctx.player_pos = moved_player
	for i in 10:
		var result: Dictionary = behavior.step(ctx, DT)
		ctx.position += (result["velocity"] as Vector2) * DT
	assert_almost_eq(ctx.position.distance_to(target), 0.0, 0.01,
		"late player movement does not retarget the dive")

	var exit_behavior := CurveDiveBehavior.new(1.2, Vector2(-120, -200))
	var exit_ctx := _ctx(Vector2(100, 360), Vector2(1500, 360))
	var saw_done := false
	for i in int(2.0 / DT):
		var result: Dictionary = exit_behavior.step(exit_ctx, DT)
		exit_ctx.position += (result["velocity"] as Vector2) * DT
		if bool(result["done"]):
			saw_done = true
			break
	assert_true(saw_done, "the dive reports done once it leaves the bounds")
	assert_false(exit_ctx.bounds.has_point(exit_ctx.position), "it is outside when done")


func test_regroup_retreats_when_hurt() -> void:
	var spawn := Vector2(600, 300)
	var retreat := Vector2(900, 300)
	var behavior := RegroupBehavior.new(0.4, 2.0, 120.0)
	var ctx := _ctx(spawn, Vector2(200, 300))
	ctx.retreat_pos = retreat
	ctx.hp_ratio = 1.0

	var healthy: Dictionary = behavior.step(ctx, DT)
	assert_lt((healthy["velocity"] as Vector2).length(), 0.001,
		"at full health it holds formation")
	assert_eq(behavior.state(), RegroupBehavior.State.ADVANCE)

	ctx.hp_ratio = 0.2
	var hurt: Dictionary = behavior.step(ctx, DT)
	var retreat_velocity: Vector2 = hurt["velocity"]
	assert_almost_eq(retreat_velocity.length(), 120.0 * 2.0, 0.01,
		"it retreats at the speed multiplier")
	assert_gt(retreat_velocity.normalized().dot((retreat - ctx.position).normalized()), 0.999,
		"it heads straight for the retreat point")
	assert_almost_eq(ctx.hp_ratio, 0.2, 0.0001, "it heals nothing")

	for i in 300:
		var result: Dictionary = behavior.step(ctx, DT)
		ctx.position += (result["velocity"] as Vector2) * DT
		if behavior.state() == RegroupBehavior.State.RETURN:
			break
	assert_eq(behavior.state(), RegroupBehavior.State.RETURN, "it reaches the retreat point")

	var back: Dictionary = behavior.step(ctx, DT)
	var back_velocity: Vector2 = back["velocity"]
	assert_almost_eq(back_velocity.length(), 120.0, 0.01, "it returns at base speed")
	assert_gt(back_velocity.normalized().dot((spawn - ctx.position).normalized()), 0.999,
		"it heads back to where it started")

	for i in 600:
		var result: Dictionary = behavior.step(ctx, DT)
		ctx.position += (result["velocity"] as Vector2) * DT
		if behavior.state() == RegroupBehavior.State.ADVANCE:
			break
	assert_eq(behavior.state(), RegroupBehavior.State.ADVANCE, "it rejoins after returning")
	assert_lt(ctx.position.distance_to(spawn), behavior.arrival_radius + 120.0 * DT)


func test_behaviors_are_deterministic_b() -> void:
	var first := _trace(12345)
	var second := _trace(12345)
	assert_eq(first, second, "the same seed produces the same trace")
	var other := _trace(999)
	assert_ne(first, other, "a different seed drives a different trace")


func _trace(seed_value: int) -> Array:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value
	var orbit := SniperOrbitBehavior.new()
	var dive := CurveDiveBehavior.new()
	var regroup := RegroupBehavior.new()
	var ctx := _ctx(Vector2(900, 360), Vector2(300, 360))
	var out := []
	for i in 240:
		ctx.player_pos = Vector2(rng.randf_range(80.0, 520.0), rng.randf_range(80.0, 640.0))
		ctx.retreat_pos = Vector2(rng.randf_range(700.0, 1200.0), rng.randf_range(60.0, 660.0))
		ctx.hp_ratio = 0.2 if rng.randf() < 0.5 else 0.9
		var orbit_result: Dictionary = orbit.step(ctx, DT)
		var dive_result: Dictionary = dive.step(ctx, DT)
		var regroup_result: Dictionary = regroup.step(ctx, DT)
		for result in [orbit_result, dive_result, regroup_result]:
			out.append(result["velocity"])
			out.append(result["fire"])
			out.append(result["done"])
		ctx.position += (orbit_result["velocity"] as Vector2) * DT
	return out
