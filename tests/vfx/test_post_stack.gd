extends GutTest


func _stack(profile: VfxProfile) -> PostStack:
	var s := PostStack.new()
	s.profile = profile
	return add_child_autofree(s)


func test_one_ordered_stack_with_backbuffer_copies() -> void:
	var s := _stack(VfxProfile.for_method("forward_plus"))
	assert_eq(s.pass_order(), PostStack.ORDER)
	assert_eq(s.backbuffer_copy_count(), PostStack.ORDER.size() - 1)
	assert_eq(s.layer, GlowSetup.CANVAS_MAX_LAYER, "inside the glow, under the HUD")


func test_shockwaves_queue_cap_and_expire() -> void:
	var s := _stack(VfxProfile.for_method("forward_plus"))
	for i in 6:
		EventBus.distortion_requested.emit(&"ring", Vector2(640, 360), {"radius": 200.0, "duration": 0.3})
	assert_eq(s.active_rings(), mini(PostStack.MAX_RINGS, s.profile.max_shockwaves))
	s.advance(0.5)
	assert_eq(s.active_rings(), 0)


func test_compat_profile_limits_shockwaves_and_blocks_crt() -> void:
	var s := _stack(VfxProfile.for_method("gl_compatibility"))
	for i in 6:
		EventBus.distortion_requested.emit(&"ring", Vector2(640, 360), {})
	assert_eq(s.active_rings(), s.profile.max_shockwaves)
	s.set_crt(true)
	assert_false(s.crt_enabled)
