extends GutTest
## TST-20: coverage for VFX scripts that no shipped test referenced by class
## name or file name. Only the pure/headless-safe parts are exercised here:
## event-block signal payloads, VfxPool lifecycle, and VfxTextures caching.
## GPU, window and audio paths stay covered by their own integration tests.

var _reduced_motion := false


func before_each() -> void:
	_reduced_motion = Settings.instance().reduced_motion_enabled
	Settings.instance().reduced_motion_enabled = false


func after_each() -> void:
	Settings.instance().reduced_motion_enabled = _reduced_motion


func _setup_block(block: VfxBlock, kind: StringName, params: Dictionary = {}) -> VfxBlock:
	var bdef := VfxBlockDef.new()
	bdef.block = kind
	bdef.params = params
	block.setup(bdef, VfxProfile.for_method("forward_plus"))
	add_child_autofree(block)
	return block


func _pool_def() -> VfxDef:
	var def := VfxDef.new()
	def.id = &"tst20_pool"
	def.pool_size = 1
	def.max_alive = 2
	def.lifetime = 100.0
	return def


func test_coverage_file_loads_and_runs() -> void:
	assert_true(true)


func test_distortion_event_block_emits_default_ring() -> void:
	var block := _setup_block(DistortionEventBlock.new(), &"distortion_event") as DistortionEventBlock
	block.global_position = Vector2(10, 20)
	watch_signals(EventBus)
	block.start({})

	assert_signal_emitted(EventBus, "distortion_requested")
	var args: Array = get_signal_parameters(EventBus, "distortion_requested")
	assert_eq(args[0], &"ring", "the default shape is a shockwave ring")
	assert_eq(args[1], Vector2(10, 20), "the block reports its own position")
	var data: Dictionary = args[2]
	assert_almost_eq(float(data["radius"]), 220.0, 0.001)
	assert_almost_eq(float(data["strength"]), 0.03, 0.001)
	assert_almost_eq(float(data["duration"]), 0.45, 0.001)
	assert_eq(data["to"], Vector2(1410, 20), "a ring points along the block's facing")


func test_distortion_event_block_scales_radius_and_honours_target() -> void:
	var block := _setup_block(DistortionEventBlock.new(), &"distortion_event",
		{"shape": "line", "radius": 100.0, "strength": 0.1, "duration": 0.3}) as DistortionEventBlock
	watch_signals(EventBus)
	block.start({"intensity": 2.0, "target_pos": Vector2(5, 6)})

	var args: Array = get_signal_parameters(EventBus, "distortion_requested")
	assert_eq(args[0], &"line")
	var data: Dictionary = args[2]
	assert_almost_eq(float(data["radius"]), 200.0, 0.001, "intensity scales the radius")
	assert_almost_eq(float(data["strength"]), 0.1, 0.001)
	assert_almost_eq(float(data["duration"]), 0.3, 0.001)
	assert_eq(data["to"], Vector2(5, 6), "a line warps toward opts.target_pos")


func test_hitstop_event_block_defaults_to_three_ticks() -> void:
	var block := _setup_block(HitstopEventBlock.new(), &"hitstop_event") as HitstopEventBlock
	watch_signals(EventBus)
	block.start({})
	assert_signal_emitted_with_parameters(EventBus, "hitstop_requested", [3])


func test_hitstop_event_block_uses_param_ticks() -> void:
	var block := _setup_block(HitstopEventBlock.new(), &"hitstop_event", {"ticks": 7}) as HitstopEventBlock
	watch_signals(EventBus)
	block.start({})
	assert_signal_emitted_with_parameters(EventBus, "hitstop_requested", [7])


func test_sound_event_block_emits_hook_and_pitch() -> void:
	var block := _setup_block(SoundBlock.new(), &"sound",
		{"hook": "enemy_hit", "pitch": 1.25}) as SoundBlock
	watch_signals(EventBus)
	block.start({})
	assert_signal_emitted_with_parameters(EventBus, "sound_requested", ["enemy_hit", 1.25])


func test_sound_event_block_applies_positional_jitter() -> void:
	var block := _setup_block(SoundBlock.new(), &"sound",
		{"hook": "enemy_hit", "pitch": 1.25, "pitch_jitter": 0.5}) as SoundBlock
	block.global_position = Vector2(3, -4)
	watch_signals(EventBus)
	block.start({})

	var expected := 1.25 + sin(3.0 * 12.9898 - 4.0 * 78.233) * 0.5
	var args: Array = get_signal_parameters(EventBus, "sound_requested")
	assert_eq(args[0], "enemy_hit")
	assert_almost_eq(float(args[1]), expected, 0.0001, "jitter is derived from the block position")


func test_post_pulse_event_block_emits_defaults() -> void:
	var block := _setup_block(PostPulseBlock.new(), &"post_pulse") as PostPulseBlock
	watch_signals(EventBus)
	block.start({})

	var args: Array = get_signal_parameters(EventBus, "post_pulse_requested")
	assert_almost_eq(float(args[0]), 0.006, 0.0001, "default chroma")
	assert_almost_eq(float(args[1]), 0.0, 0.0001, "no flash by default")
	assert_almost_eq(float(args[2]), 0.2, 0.0001, "default duration")


func test_post_pulse_event_block_respects_reduced_motion() -> void:
	Settings.instance().reduced_motion_enabled = true
	var block := _setup_block(PostPulseBlock.new(), &"post_pulse",
		{"chroma": 0.05, "flash": 0.3, "duration": 0.9}) as PostPulseBlock
	watch_signals(EventBus)
	block.start({})
	assert_signal_not_emitted(EventBus, "post_pulse_requested",
		"reduced motion suppresses chroma and flashes")


func test_vfx_pool_prewarms_and_reuses_released_instances() -> void:
	var host := add_child_autofree(Node.new()) as Node
	var pool := VfxPool.new(_pool_def(), VfxProfile.new(), host)
	pool.prewarm()
	assert_eq(pool.created, 1, "prewarm builds pool_size instances")
	assert_eq(pool.idle.size(), 1)

	var first := pool.acquire()
	first.play(Vector2.ZERO, {})
	assert_eq(pool.live_count(), 1)
	assert_eq(first.generation, 1)
	assert_eq(first.serial, 1)

	first.release()
	assert_eq(pool.live_count(), 0, "release returns the instance to the pool")
	assert_eq(pool.idle.size(), 1)

	var again := pool.acquire()
	assert_same(again, first, "the pool reuses the released node")
	assert_eq(pool.created, 1, "reuse does not allocate another instance")
	assert_eq(again.generation, 2, "each acquisition bumps the generation")
	assert_eq(again.serial, 2)


func test_vfx_pool_steals_oldest_when_full() -> void:
	var host := add_child_autofree(Node.new()) as Node
	var pool := VfxPool.new(_pool_def(), VfxProfile.new(), host)

	var first := pool.acquire()
	first.play(Vector2.ZERO, {})
	var second := pool.acquire()
	second.play(Vector2.ZERO, {})
	assert_eq(pool.created, 2, "the pool grows up to max_alive")

	var third := pool.acquire()
	third.play(Vector2.ZERO, {})
	assert_same(third, first, "the oldest live instance is stolen")
	assert_eq(pool.steals, 1)
	assert_eq(pool.created, 2, "stealing never allocates past max_alive")
	assert_eq(pool.live_count(), 2)
	assert_eq(third.generation, 2, "a stolen instance is generation-tagged again")


func test_vfx_textures_white_is_a_cached_single_pixel() -> void:
	var tex := VfxTextures.get_texture("white")
	assert_not_null(tex)
	assert_eq(tex.get_size(), Vector2(1, 1))
	assert_same(tex, VfxTextures.get_texture("white"), "textures are generated once")
	var image := tex.get_image()
	assert_not_null(image)
	assert_eq(image.get_pixel(0, 0), Color.WHITE)


func test_vfx_textures_named_shapes_have_stable_sizes() -> void:
	assert_eq(VfxTextures.get_texture("spark").get_size(), Vector2(64, 16))
	assert_eq(VfxTextures.get_texture("ring").get_size(), Vector2(64, 64))
	assert_eq(VfxTextures.get_texture("smoke").get_size(), Vector2(64, 64))
	var unknown := VfxTextures.get_texture("tst20_unknown")
	assert_eq(unknown.get_size(), Vector2(64, 64), "unknown names fall back to the soft radial")
	assert_same(unknown, VfxTextures.get_texture("tst20_unknown"))
