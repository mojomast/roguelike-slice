extends GutTest


func test_profile_picked_by_rendering_method() -> void:
	var fp := VfxProfile.for_method("forward_plus")
	assert_false(fp.compat)
	assert_true(fp.hdr_2d)
	var gl := VfxProfile.for_method("gl_compatibility")
	assert_true(gl.compat)
	assert_false(gl.hdr_2d, "HDR 2D is not available on Compatibility")
	assert_false(gl.gpu_particles)
	assert_lt(gl.glow_threshold, fp.glow_threshold, "SDR glow needs a lower threshold")
	assert_gt(gl.beam_width_mult, 1.0)


func test_unknown_method_falls_back_to_compat() -> void:
	assert_true(VfxProfile.for_method("some_future_renderer").compat)


func test_emitter_uses_cpu_particles_on_compat_and_gpu_on_forward() -> void:
	var bdef := VfxBlockDef.new()
	bdef.block = &"emitter"
	bdef.params = {"amount": 8}
	var cpu := EmitterBlock.new()
	cpu.setup(bdef, VfxProfile.for_method("gl_compatibility"))
	add_child_autofree(cpu)
	assert_true(cpu.particle_node() is CPUParticles2D)
	var gpu := EmitterBlock.new()
	gpu.setup(bdef, VfxProfile.for_method("forward_plus"))
	add_child_autofree(gpu)
	assert_true(gpu.particle_node() is GPUParticles2D)


func test_glow_setup_uses_canvas_background_and_profile_threshold() -> void:
	var glow: GlowSetup = add_child_autofree(GlowSetup.new())
	var p := VfxProfile.for_method("forward_plus")
	glow.apply(p)
	assert_eq(glow.environment.background_mode, Environment.BG_CANVAS)
	assert_true(glow.environment.glow_enabled)
	assert_almost_eq(glow.environment.glow_hdr_threshold, p.glow_threshold, 0.001)
	assert_eq(glow.environment.background_canvas_max_layer, GlowSetup.CANVAS_MAX_LAYER)
