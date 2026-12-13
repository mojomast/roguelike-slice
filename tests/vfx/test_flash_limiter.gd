extends GutTest


func test_flashes_capped_per_second() -> void:
	var limiter := FlashLimiter.new()
	for i in FlashLimiter.MAX_FLASHES_PER_SEC:
		assert_almost_eq(limiter.request(float(i) * 0.1, 1.0), 1.0, 0.0001,
			"full flash %d inside the budget" % i)
	assert_eq(limiter.recent_count(0.3), FlashLimiter.MAX_FLASHES_PER_SEC)
	assert_almost_eq(limiter.request(0.3, 1.0), FlashLimiter.SOFT_INTENSITY, 0.0001,
		"first flash over the budget is softened")
	assert_almost_eq(limiter.request(0.4, 1.0), FlashLimiter.SOFT_INTENSITY, 0.0001,
		"later flash over the budget stays soft")
	assert_gt(limiter.recent_count(0.4), FlashLimiter.MAX_FLASHES_PER_SEC)


func test_large_luminance_jumps_are_softened() -> void:
	var limiter := FlashLimiter.new()
	assert_almost_eq(limiter.request(0.0, 0.2), 0.2, 0.0001, "first flash is unclamped")
	var jumped := limiter.request(0.1, 1.0)
	assert_almost_eq(jumped, 0.2 + FlashLimiter.MAX_DELTA, 0.0001,
		"rise is clamped to MAX_DELTA over the previous flash")
	assert_lt(jumped, 1.0)
	var steady := limiter.request(1.5, 0.7)
	assert_almost_eq(steady, 0.7, 0.0001, "a small rise is allowed through")


func test_reduced_flashing_setting() -> void:
	var limiter := FlashLimiter.new()
	limiter.set_reduced_flashing(true)
	assert_true(limiter.is_reduced_flashing())
	assert_almost_eq(limiter.request(0.0, 1.0), FlashLimiter.REDUCED_CAP, 0.0001)
	assert_almost_eq(limiter.request(0.1, 0.6), FlashLimiter.REDUCED_CAP, 0.0001)
	limiter.set_reduced_flashing(false)
	assert_false(limiter.is_reduced_flashing())
	assert_almost_eq(limiter.request(2.0, 0.4), 0.4, 0.0001,
		"full intensity returns once reduction is off")


func test_window_rolls_forward() -> void:
	var limiter := FlashLimiter.new()
	limiter.request(0.0, 1.0)
	limiter.request(0.2, 1.0)
	limiter.request(0.4, 1.0)
	assert_almost_eq(limiter.request(0.5, 1.0), FlashLimiter.SOFT_INTENSITY, 0.0001)
	assert_eq(limiter.recent_count(0.5), 4)
	assert_eq(limiter.recent_count(1.25), 2, "oldest flashes leave the window")
	var allowed := limiter.request(1.6, 1.0)
	assert_eq(limiter.recent_count(1.6), 1, "the window has rolled past every old flash")
	assert_almost_eq(allowed, FlashLimiter.SOFT_INTENSITY + FlashLimiter.MAX_DELTA, 0.0001,
		"budget is free again, only the luminance step applies")
