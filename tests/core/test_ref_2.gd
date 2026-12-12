extends GutTest


func test_step_velocity_turns_and_accelerates() -> void:
	var v := BulletFieldMath.step_velocity(Vector2(100.0, 0.0), 90.0, 20.0, 40.0, 0.5)
	var expected := Vector2(100.0, 0.0).rotated(deg_to_rad(45.0)).normalized() * 110.0
	assert_almost_eq(v.x, expected.x, 0.001)
	assert_almost_eq(v.y, expected.y, 0.001)


func test_wave_motion_is_perpendicular_to_travel() -> void:
	var motion := BulletFieldMath.wave_motion(Vector2(100.0, 0.0), 10.0, 0.25, 0.0, 0.0, 1.0)
	assert_almost_eq(motion.x, 0.0, 0.001)
	assert_almost_eq(motion.y, -10.0, 0.001)


func test_vertical_bounce_side_respects_direction_and_limit() -> void:
	assert_eq(BulletFieldMath.vertical_bounce_side(-1.0, -5.0, 0.0, 100.0, 0, 2), -1)
	assert_eq(BulletFieldMath.vertical_bounce_side(101.0, 5.0, 0.0, 100.0, 0, 2), 1)
	assert_eq(BulletFieldMath.vertical_bounce_side(-1.0, 5.0, 0.0, 100.0, 0, 2), 0)
	assert_eq(BulletFieldMath.vertical_bounce_side(-1.0, -5.0, 0.0, 100.0, 2, 2), 0)


func test_reflection_and_culling_match_play_bounds() -> void:
	assert_almost_eq(BulletFieldMath.reflected_y(-3.0, 0.0, -1), 3.0, 0.001)
	assert_almost_eq(BulletFieldMath.reflected_y(103.0, 100.0, 1), 97.0, 0.001)
	var play_bounds := Rect2(0.0, 0.0, 1280.0, 720.0)
	assert_false(BulletFieldMath.expired_or_outside(1.0, 2.0, Vector2(10.0, 10.0), play_bounds))
	assert_true(BulletFieldMath.expired_or_outside(2.0, 2.0, Vector2(10.0, 10.0), play_bounds))
	assert_true(BulletFieldMath.expired_or_outside(1.0, 2.0, Vector2(-1.0, 10.0), play_bounds))
