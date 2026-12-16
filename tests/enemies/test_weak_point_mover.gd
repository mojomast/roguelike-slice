extends GutTest


func test_roaming_point_locks_before_body_exposure() -> void:
	var mover := WeakPointMover.new(82)
	assert_eq(mover.state(14), WeakPointMover.new(82).state(14))
	assert_ne(mover.state(0).offset, mover.state(40).offset)
	var tell := mover.state(110)
	assert_true(tell.warning)
	assert_false(tell.attacking)
	assert_eq(tell.offset, mover.state(150).offset)
	assert_true(mover.state(150).attacking)
	assert_gt(mover.damage_scale(150, Vector2.ZERO), mover.damage_scale(110, Vector2.ZERO))
	assert_gt(mover.damage_scale(150, tell.offset), mover.damage_scale(150, Vector2.ZERO))
	assert_eq(mover.damage_scale(181, Vector2.ZERO), 1.0)
