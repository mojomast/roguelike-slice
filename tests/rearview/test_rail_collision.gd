extends GutTest

const PROJECTOR_SCRIPT = preload("res://src/rearview/depth_projector.gd")
const COLLISION_SCRIPT = preload("res://src/rearview/rail_collision.gd")
const SPACE_SCRIPT = preload("res://src/rearview/rail_space.gd")


func _circles_overlap(a: Vector2, ar: float, b: Vector2, br: float) -> bool:
	return a.distance_squared_to(b) <= (ar + br) * (ar + br)


func _configured_space() -> RailSpace:
	var space: RailSpace = SPACE_SCRIPT.new(10)
	space.max_age = 20.0
	space.depth_bounds = Vector2(-50.0, 220.0)
	space.lateral_limit = 70.0
	space.vertical_limit = 70.0
	space.spawn(1, Vector3(0, 0, 60), Vector3(0, 0, -4), 1.0, 8.0)
	space.spawn(2, Vector3(4, 2, 90), Vector3(-1, 0.2, -8), 1.5, 5.0)
	space.spawn(3, Vector3(-8, -3, 30), Vector3(3, 0, -12), 0.5, 2.0)
	space.spawn(4, Vector3(0, 0, 8), Vector3(0, 0, -12), 0.5, 0.0)
	space.spawn(5, Vector3(20, 0, 100), Vector3(50, 0, 0), 1.0, 0.0)
	space.spawn(6, Vector3(0, 0, 100), Vector3(0, 0, 40), 1.0, 0.0)
	for entity_id in range(100, 104):
		space.spawn(entity_id, Vector3(0, 0, 400), Vector3.ZERO, 0.25, 1.0)
	return space


func test_hits_agree_with_on_screen_overlap() -> void:
	var projector: DepthProjector = PROJECTOR_SCRIPT.new(Vector2(1280, 720), 60.0, 700.0, 0.5, 0.1)
	var rng := RandomNumberGenerator.new()
	rng.seed = 12648430
	for depth: float in [2.0, 7.0, 30.0]:
		for index in 48:
			var a_screen := Vector2(rng.randf_range(240, 1040), rng.randf_range(140, 580))
			var b_screen: Vector2 = a_screen + Vector2(rng.randf_range(-70, 70), rng.randf_range(-70, 70))
			b_screen.x = clampf(b_screen.x, 120.0, 1160.0)
			b_screen.y = clampf(b_screen.y, 100.0, 620.0)
			var ar_pixels: float = rng.randf_range(6, 36)
			var br_pixels: float = rng.randf_range(6, 36)
			var scale: float = projector.focal_pixels() / depth
			var a_pos: Vector3 = projector.unproject(a_screen, depth)
			var b_pos: Vector3 = projector.unproject(b_screen, depth)
			var ar: float = ar_pixels / scale
			var br: float = br_pixels / scale
			var logical_hit: bool = RailCollision.spheres_overlap(a_pos, ar, b_pos, br, 0.0)
			var projected_a: Dictionary = projector.project(a_pos)
			var projected_b: Dictionary = projector.project(b_pos)
			var screen_a: Vector2 = projected_a["screen"]
			var screen_b: Vector2 = projected_b["screen"]
			var screen_hit: bool = _circles_overlap(screen_a, ar_pixels, screen_b, br_pixels)
			assert_eq(logical_hit, screen_hit, "sphere parity at depth %s, case %s" % [depth, index])

	for depth: float in [3.0, 18.0]:
		for index in 32:
			var a_screen := Vector2(rng.randf_range(260, 1020), rng.randf_range(160, 560))
			var b_screen: Vector2 = a_screen + Vector2(rng.randf_range(-80, 80), rng.randf_range(-80, 80))
			b_screen.x = clampf(b_screen.x, 120.0, 1160.0)
			b_screen.y = clampf(b_screen.y, 100.0, 620.0)
			var scale: float = projector.focal_pixels() / depth
			var a_half_pixels := Vector2(rng.randf_range(8, 40), rng.randf_range(8, 40))
			var b_half_pixels := Vector2(rng.randf_range(8, 40), rng.randf_range(8, 40))
			var a_pos: Vector3 = projector.unproject(a_screen, depth)
			var b_pos: Vector3 = projector.unproject(b_screen, depth)
			var a_half := Vector3(a_half_pixels.x / scale, a_half_pixels.y / scale, 0.4)
			var b_half := Vector3(b_half_pixels.x / scale, b_half_pixels.y / scale, 0.7)
			var logical_hit: bool = RailCollision.boxes_overlap(a_pos, a_half, b_pos, b_half, 0.0)
			var screen_hit: bool = projector.projected_rect(a_pos, Vector2(a_half.x, a_half.y)).intersects(
				projector.projected_rect(b_pos, Vector2(b_half.x, b_half.y)), true)
			assert_eq(logical_hit, screen_hit, "box parity at depth %s, case %s" % [depth, index])

	assert_true(RailCollision.spheres_overlap(Vector3(0, 0, 10), 1.0, Vector3(0, 0, 12.5), 1.0, 0.5),
		"the sphere depth slab includes both radii and its configured tolerance")
	assert_false(RailCollision.spheres_overlap(Vector3(0, 0, 10), 1.0, Vector3(0, 0, 12.5), 1.0, 0.49))
	assert_true(RailCollision.boxes_overlap(Vector3.ZERO, Vector3.ONE * 0.25,
		Vector3(0, 0, 1), Vector3.ONE * 0.25, 0.5), "touching box depth slabs collide")
	assert_false(RailCollision.boxes_overlap(Vector3.ZERO, Vector3.ONE * 0.25,
		Vector3(0, 0, 1), Vector3.ONE * 0.25, 0.49))
	assert_true(RailCollision.sphere_box_overlap(Vector3(1.5, 0, 10), 0.5,
		Vector3(0, 0, 10), Vector3(1, 1, 0.5), 0.0), "sphere touches the closest box edge")
	assert_false(RailCollision.sphere_box_overlap(Vector3(2.0, 0, 10), 0.5,
		Vector3(0, 0, 10), Vector3(1, 1, 0.5), 0.0))

	var near_circle := Vector3(0, 0, 10)
	var far_circle := Vector3(0, 0, 12.5)
	var near_screen: Vector2 = projector.project(near_circle)["screen"]
	var far_screen: Vector2 = projector.project(far_circle)["screen"]
	assert_true(_circles_overlap(near_screen, projector.projected_radius(1.0, 10.0),
		far_screen, projector.projected_radius(1.0, 12.5)), "different-depth sprites can overlap on screen")
	assert_false(RailCollision.spheres_overlap(near_circle, 1.0, far_circle, 1.0, 0.49),
		"the logical slab rejects that different-depth perspective overlap")


func test_simulation_is_deterministic_across_runs() -> void:
	var first: RailSpace = _configured_space()
	var second: RailSpace = _configured_space()
	assert_eq(first.count, first.capacity, "the fixture fills the bounded pool")
	assert_eq(first.spawn(999, Vector3.ZERO, Vector3.ZERO, 1.0), -1, "overflow is rejected")
	assert_eq(first.spawn(1, Vector3.ZERO, Vector3.ZERO, 1.0), -1, "duplicate ids are rejected")
	var initial: Dictionary = first.snapshot()
	var first_rng := RandomNumberGenerator.new()
	var second_rng := RandomNumberGenerator.new()
	first_rng.seed = 908172
	second_rng.seed = 908172
	for tick in 240:
		var step_time: float = float(tick + 1) * RailSpace.FIXED_DT
		assert_true(first.step(RailSpace.FIXED_DT, step_time, first_rng))
		assert_true(second.step(RailSpace.FIXED_DT, step_time, second_rng))
		if tick == 29:
			assert_gte(first.spawn(7, Vector3(2, -1, 150), Vector3(1, 0, -20), 1.0, 4.0), 0)
			assert_gte(second.spawn(7, Vector3(2, -1, 150), Vector3(1, 0, -20), 1.0, 4.0), 0)
		if tick == 44:
			assert_true(first.despawn(2))
			assert_true(second.despawn(2))
		if tick == 59:
			assert_gte(first.spawn(8, Vector3(-2, 1, 120), Vector3(0, 1, -10), 1.0, 3.0), 0)
			assert_gte(second.spawn(8, Vector3(-2, 1, 120), Vector3(0, 1, -10), 1.0, 3.0), 0)
		if tick % 30 == 29:
			assert_eq(first.snapshot(), second.snapshot(), "identical snapshots at tick %s" % (tick + 1))
			assert_eq(first_rng.state, second_rng.state, "identical RNG states at tick %s" % (tick + 1))

	assert_eq(first.snapshot(), second.snapshot())
	assert_ne(first.snapshot(), initial, "the fixed steps advanced and culled the simulation")
	assert_eq(first.tick_count, 240)
	assert_eq(first.ids.size(), first.capacity, "the id array remains bounded")
	assert_eq(first.positions.size(), first.capacity, "the position array remains bounded")
	assert_eq(first.velocities.size(), first.capacity, "the velocity array remains bounded")
	assert_lte(first.count, first.capacity)
	assert_ne(first_rng.state, 908172, "seeded lateral wander consumed the supplied RNG")
	assert_false(first.step(0.016, 4.0, first_rng), "non-fixed steps are rejected without advancing")
	assert_eq(first.tick_count, 240)
