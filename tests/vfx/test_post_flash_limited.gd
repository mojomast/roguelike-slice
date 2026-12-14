extends GutTest
## WIRE-FLASHSAFE: PostStack routes the flash half of a pulse through a
## FlashLimiter. A lone pulse keeps today's intensity; a burst is capped; the
## accessibility flash-reduction option keeps every applied flash at or below
## FlashLimiter.REDUCED_CAP.

var _motion := false
var _previous_live: AccessibilityOptions = null


func before_each() -> void:
	_previous_live = AccessibilityOptions.live
	AccessibilityOptions.live = null
	_motion = Settings.instance().reduced_motion_enabled
	Settings.instance().reduced_motion_enabled = false


func after_each() -> void:
	Settings.instance().reduced_motion_enabled = _motion
	AccessibilityOptions.live = _previous_live


func _stack() -> PostStack:
	var s := PostStack.new()
	s.profile = VfxProfile.new()
	return add_child_autofree(s)


func test_lone_pulse_is_unchanged() -> void:
	var s := _stack()
	EventBus.post_pulse_requested.emit(0.012, 0.6, 0.2)
	assert_almost_eq(s.last_flash_applied(), 0.6, 0.0001,
		"a lone pulse is never reduced")
	assert_almost_eq(float(s.get("_flash_peak")), 0.6, 0.0001,
		"the grade pass still receives the authored intensity")


func test_burst_of_pulses_is_capped() -> void:
	var s := _stack()
	for i in 10:
		EventBus.post_pulse_requested.emit(0.0, 1.0, 0.1)
	var applied: Array[float] = s.applied_flashes()
	assert_eq(applied.size(), 10, "every pulse was considered")
	var full := 0
	for value: float in applied:
		if value >= 1.0 - 0.0001:
			full += 1
		else:
			assert_lte(value, FlashLimiter.SOFT_INTENSITY + 0.0001,
				"over-budget flashes are softened to SOFT_INTENSITY")
	assert_lte(full, FlashLimiter.MAX_FLASHES_PER_SEC,
		"no more than the per-second budget lands at full strength")
	assert_gt(full, 0, "the budget is spent before softening starts")


func test_reduced_option_caps_every_pulse() -> void:
	var opts := AccessibilityOptions.new()
	opts.flash_reduction = true
	AccessibilityOptions.live = opts
	var s := _stack()
	for i in 10:
		EventBus.post_pulse_requested.emit(0.01, 1.0, 0.1)
	var applied: Array[float] = s.applied_flashes()
	assert_eq(applied.size(), 10, "every pulse was considered")
	for value: float in applied:
		assert_lte(value, FlashLimiter.REDUCED_CAP + 0.0001,
			"reduced flashing keeps every applied flash under the ceiling")
	assert_lte(s.last_flash_applied(), FlashLimiter.REDUCED_CAP + 0.0001)
