extends GutTest

var _prev_reduced_motion := false


func before_each() -> void:
	_prev_reduced_motion = Settings.instance().reduced_motion_enabled
	Settings.instance().reduced_motion_enabled = false


func after_each() -> void:
	Settings.instance().reduced_motion_enabled = _prev_reduced_motion


func _stack(profile: VfxProfile = null) -> PostStack:
	var s := PostStack.new()
	s.profile = profile if profile != null else VfxProfile.for_method("forward_plus")
	return add_child_autofree(s)


func _make_haze_block(params: Dictionary = {}) -> HeatHazeBlock:
	var bdef := VfxBlockDef.new()
	bdef.block = &"heat_haze"
	bdef.params = params
	var block: HeatHazeBlock = VfxBlocks.create(&"heat_haze")
	add_child_autofree(block)
	block.setup(bdef, VfxProfile.for_method("forward_plus"))
	return block


func test_heat_haze_region_hidden_when_idle() -> void:
	var s := _stack()
	var haze_pass: ColorRect = s.passes[&"heat_haze"]
	assert_eq(s.active_haze_regions(), 0, "no haze regions at startup")
	assert_false(haze_pass.visible, "heat haze pass is hidden when idle")
	s.advance(0.1)
	assert_false(haze_pass.visible, "heat haze pass stays hidden while idle")

	var block := _make_haze_block({"size": Vector2(200.0, 80.0), "strength": 0.01})
	block.global_position = Vector2(960.0, 360.0)
	block.start({})
	s.advance(0.016)
	assert_eq(s.active_haze_regions(), 1, "active block registers one region")
	assert_true(haze_pass.visible, "heat haze pass becomes visible when a region is active")
	var haze_mat: ShaderMaterial = haze_pass.material
	assert_eq(int(haze_mat.get_shader_parameter("region_count")), 1)

	block.stop()
	s.advance(0.016)
	assert_eq(s.active_haze_regions(), 0, "stopping block unregisters its region")
	assert_false(haze_pass.visible, "heat haze pass hides again once idle")
	assert_eq(int(haze_mat.get_shader_parameter("region_count")), 0)


func test_reduced_motion_blocks_flash() -> void:
	Settings.instance().reduced_motion_enabled = true
	var s := _stack()
	var grade_mat: ShaderMaterial = s.passes[&"grade"].material
	var haze_pass: ColorRect = s.passes[&"heat_haze"]

	EventBus.post_pulse_requested.emit(0.02, 0.8, 0.25)
	var pulse_def := VfxBlockDef.new()
	pulse_def.block = &"post_pulse"
	pulse_def.params = {"chroma": 0.02, "flash": 0.8, "duration": 0.25}
	var pulse_block: VfxBlock = VfxBlocks.create(&"post_pulse")
	add_child_autofree(pulse_block)
	pulse_block.setup(pulse_def, s.profile)
	pulse_block.start({})

	var haze_block := _make_haze_block({"size": Vector2(180.0, 90.0)})
	haze_block.start({})

	s.advance(0.016)
	assert_almost_eq(float(grade_mat.get_shader_parameter("flash")), 0.0, 0.0001,
		"reduced motion blocks screen flash")
	assert_almost_eq(float(grade_mat.get_shader_parameter("chroma")), 0.0, 0.0001,
		"reduced motion blocks chroma pulse")
	assert_false(haze_pass.visible, "reduced motion suppresses heat haze")

	Settings.instance().reduced_motion_enabled = false
	EventBus.post_pulse_requested.emit(0.015, 0.6, 0.3)
	s.advance(0.016)
	assert_gt(float(grade_mat.get_shader_parameter("flash")), 0.0,
		"flash works when reduced motion is off")
	assert_gt(float(grade_mat.get_shader_parameter("chroma")), 0.0,
		"chroma works when reduced motion is off")
	assert_true(haze_pass.visible, "heat haze resumes when reduced motion is off")
	haze_block.stop()


func test_heat_haze_respects_region_cap() -> void:
	var s := _stack()
	s.max_haze_regions = 3
	var blocks: Array[HeatHazeBlock] = []
	for i in 6:
		var block := _make_haze_block({"size": Vector2(120.0, 60.0)})
		block.global_position = Vector2(200.0 + float(i) * 140.0, 360.0)
		block.start({})
		blocks.append(block)
	assert_eq(s.active_haze_regions(), 3, "active regions capped at max_haze_regions")
	s.advance(0.016)
	var haze_mat: ShaderMaterial = s.passes[&"heat_haze"].material
	assert_eq(int(haze_mat.get_shader_parameter("region_count")), 3,
		"shader receives at most max_haze_regions")
	assert_true((s.passes[&"heat_haze"] as ColorRect).visible)

	s.max_haze_regions = 2
	s.advance(0.016)
	assert_eq(s.active_haze_regions(), 2, "lowering max_haze_regions trims excess regions")
	assert_eq(int(haze_mat.get_shader_parameter("region_count")), 2)

	for block in blocks:
		block.stop()
	s.advance(0.016)
	assert_eq(s.active_haze_regions(), 0)
	assert_false((s.passes[&"heat_haze"] as ColorRect).visible)
