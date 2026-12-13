extends GutTest


func test_hold_completes_after_duration() -> void:
	var action := HoldAction.new(1.0, 2.0)
	assert_false(action.update(true, 0.0))
	assert_false(action.update(true, 0.5))
	assert_almost_eq(action.progress(0.5), 0.5, 0.001)
	assert_false(action.update(true, 0.99))
	assert_true(action.update(true, 1.0))
	assert_false(action.update(true, 1.5))
	assert_almost_eq(action.progress(1.5), 1.0, 0.001)


func test_release_resets_progress() -> void:
	var action := HoldAction.new(1.0, 2.0)
	assert_false(action.update(true, 0.0))
	assert_false(action.update(true, 0.25))
	assert_almost_eq(action.progress(0.25), 0.25, 0.001)
	assert_false(action.update(false, 0.25))
	assert_almost_eq(action.progress(0.25), 0.25, 0.001)
	assert_almost_eq(action.progress(0.25 + HoldAction.DECAY_S), 0.0, 0.001)
	assert_false(action.update(true, 1.0))
	assert_almost_eq(action.progress(1.0), 0.0, 0.001)
	assert_false(action.update(true, 1.5))
	assert_almost_eq(action.progress(1.5), 0.5, 0.001)


func test_cooldown_blocks_repeat() -> void:
	var action := HoldAction.new(1.0, 2.0)
	assert_false(action.update(true, 0.0))
	assert_true(action.update(true, 1.0))
	assert_false(action.update(false, 1.5))
	assert_false(action.update(true, 2.0))
	assert_false(action.update(true, 2.5))
	assert_false(action.update(false, 2.5))
	assert_false(action.update(true, 3.5))
	assert_false(action.update(true, 4.0))
	assert_true(action.update(true, 4.5))
	assert_false(action.update(true, 6.5))
	assert_false(action.update(true, 21.0))
	assert_false(action.update(false, 21.0))
	assert_false(action.update(true, 22.0))
	assert_true(action.update(true, 23.0))


func test_progress_decays_after_release() -> void:
	var action := HoldAction.new(1.0, 2.0)
	assert_false(action.update(true, 0.0))
	assert_false(action.update(true, 0.6))
	var held := action.progress(0.6)
	assert_almost_eq(held, 0.6, 0.001)
	assert_false(action.update(false, 0.6))
	var half := action.progress(0.6 + HoldAction.DECAY_S * 0.5)
	assert_almost_eq(half, 0.3, 0.001)
	assert_gt(half, 0.0)
	assert_lt(half, held)
	assert_almost_eq(action.progress(0.6 + HoldAction.DECAY_S), 0.0, 0.001)
