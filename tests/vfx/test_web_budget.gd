extends GutTest


func test_web_budget_does_not_mutate_desktop_compatibility() -> void:
	var web := VfxProfile.for_method("gl_compatibility", true)
	var desktop := VfxProfile.for_method("gl_compatibility", false)
	assert_true(web.compat)
	assert_true(web.web_budget)
	assert_false(web.post_distortion)
	assert_true(desktop.post_distortion)
	assert_false(desktop.web_budget)
	assert_lt(web.max_lights, desktop.max_lights)


func test_browser_only_copies_the_screen_during_an_active_pulse() -> void:
	var stack := PostStack.new()
	stack.profile = VfxProfile.for_method("gl_compatibility", true)
	add_child_autofree(stack)
	var settings := Settings.instance()
	var reduced := settings.reduced_motion_enabled
	settings.reduced_motion_enabled = false
	stack.advance(0.1)
	for copy: BackBufferCopy in stack._copies.values():
		assert_false(copy.visible)
	stack._on_distortion(&"ring", Vector2.ZERO, {})
	assert_eq(stack.active_rings(), 0)
	stack._on_pulse(0.02, 0.3, 0.1)
	stack.advance(0.016)
	assert_true(stack.passes[&"grade"].visible)
	assert_true(stack._copies[&"grade"].visible)
	stack.advance(0.2)
	assert_false(stack.passes[&"grade"].visible)
	assert_false(stack._copies[&"grade"].visible)
	settings.reduced_motion_enabled = reduced
