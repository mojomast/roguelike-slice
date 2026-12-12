extends GutTest
## Emitter, flipbook and light-pop contracts from VFX-05: one-shot emitters
## re-arm with restart(), Compatibility stays on CPUParticles2D, the light
## budget caps live pops, and a flipbook without art draws nothing.


func after_each() -> void:
	LightPopBlock.live_lights = 0


func _emitter(params: Dictionary, p_profile: VfxProfile) -> EmitterBlock:
	var bdef := VfxBlockDef.new()
	bdef.block = &"emitter"
	bdef.params = params
	var block := EmitterBlock.new()
	block.setup(bdef, p_profile)
	add_child_autofree(block)
	return block


func _light_pop(p_profile: VfxProfile) -> LightPopBlock:
	var bdef := VfxBlockDef.new()
	bdef.block = &"light_pop"
	bdef.params = {"duration": 0.1}
	var block := LightPopBlock.new()
	block.setup(bdef, p_profile)
	add_child_autofree(block)
	return block


func test_emitter_restarts_not_emit_particle() -> void:
	var block := _emitter({"amount": 8, "lifetime": 0.1}, VfxProfile.for_method("forward_plus"))
	var node := block.particle_node()
	block.start({})
	assert_true(node.emitting, "a one-shot starts emitting on play")
	for i in 12:
		block.tick(1.0 / 60.0)
	block.reset()
	assert_false(node.emitting, "reset disarms the pooled emitter")
	block.start({})
	assert_true(node.emitting, "reuse calls restart() to replay the one-shot")
	assert_same(node, block.particle_node(), "reuse keeps the node instead of emitting particles one by one")


func test_compat_uses_cpu_path() -> void:
	var compat := VfxProfile.for_method("gl_compatibility")
	assert_true(compat.compat, "the Compatibility profile is selected")
	var block := _emitter({"amount": 8}, compat)
	assert_true(block.particle_node() is CPUParticles2D, "Compatibility always takes the CPU path")

	var forced := VfxProfile.new()
	forced.compat = true
	forced.gpu_particles = true
	var forced_block := _emitter({"amount": 8}, forced)
	assert_true(forced_block.particle_node() is CPUParticles2D,
		"the compat flag wins even if a GPU path was requested")


func test_light_pop_respects_cap() -> void:
	LightPopBlock.live_lights = 0
	var profile := VfxProfile.new()
	profile.max_lights = 2
	var first := _light_pop(profile)
	var second := _light_pop(profile)
	var third := _light_pop(profile)
	for block in [first, second, third]:
		block.start({})
	assert_eq(LightPopBlock.live_lights, 2, "the global cap bounds live lights")
	assert_false(third.running, "a pop above the cap is skipped, not queued")
	first.tick(0.2)
	assert_eq(LightPopBlock.live_lights, 1, "finishing a pop frees its light slot")
	var fourth := _light_pop(profile)
	fourth.start({})
	assert_true(fourth.running, "the freed slot can be reused")
	assert_eq(LightPopBlock.live_lights, 2)


func test_flipbook_draws_nothing_without_key() -> void:
	var bdef := VfxBlockDef.new()
	bdef.block = &"flipbook"
	bdef.params = {"key": "absent_strip", "duration": 0.2}
	var block := FlipbookBlock.new()
	block.setup(bdef, VfxProfile.for_method("forward_plus"))
	add_child_autofree(block)
	block.start({})
	assert_false(block.running, "no art entry means the block stays idle")
	assert_false(block.visible, "missing art draws nothing")
	assert_true(block.is_finished(), "the idle block does not hold the effect open")
	block.tick(0.5)
	assert_false(block.visible, "ticking a missing-key flipbook still draws nothing")
