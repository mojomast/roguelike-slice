extends GutTest
## TST-COVER-D: headless contracts for the two block classes no other test
## names. GlowSpriteBlock is an additive quad that scales and fades; RingBlock
## is an expanding arc. Both are built once and reused from the pool, so the
## tests cover default values, param overrides, finish timing and a clean free.

const ORB_GLOW: Material = preload("res://assets/vfx/materials/orb_glow.tres")


func _setup_block(block: VfxBlock, kind: StringName, params: Dictionary = {},
		material: Material = null) -> VfxBlock:
	var bdef := VfxBlockDef.new()
	bdef.block = kind
	bdef.params = params
	bdef.material = material
	block.setup(bdef, VfxProfile.for_method("forward_plus"))
	add_child_autofree(block)
	return block


func test_glow_sprite_block_builds_with_defaults() -> void:
	var block := _setup_block(GlowSpriteBlock.new(), &"glow_sprite") as GlowSpriteBlock
	assert_not_null(block.material, "the default build assigns a material")
	assert_same(block.material, ORB_GLOW, "the default look is the orb glow quad")
	assert_false(block.visible, "setup leaves the pooled block hidden")
	assert_false(block.running)

	block.start({})
	assert_true(block.running, "start arms the block")
	assert_true(block.visible, "start reveals the block")
	assert_almost_eq(block.scale.x, 1.0, 0.0001, "default scale_from is 1")
	assert_almost_eq(block.scale.y, 1.0, 0.0001, "the default stretch is 1")
	assert_almost_eq(block.modulate.a, 1.0, 0.0001, "fade=out starts fully opaque")
	assert_almost_eq(block.modulate.r, 2.0, 0.0001, "the default colour is bright")

	block.tick(0.1)
	assert_false(block.is_finished(), "the default duration is longer than 0.1s")
	block.tick(0.1)
	assert_true(block.is_finished(), "elapsed past the default 0.15s duration finishes")

	block.reset()
	assert_false(block.running, "reset disarms the pooled block")
	assert_false(block.visible, "reset hides the pooled block")

	var disposable := GlowSpriteBlock.new()
	disposable.setup(VfxBlockDef.new(), VfxProfile.for_method("forward_plus"))
	disposable.start({})
	disposable.tick(0.05)
	disposable.free()
	assert_false(is_instance_valid(disposable), "a started block frees without leaking")


func test_glow_sprite_block_honours_params() -> void:
	var custom_material := ShaderMaterial.new()
	var block := _setup_block(GlowSpriteBlock.new(), &"glow_sprite",
		{"duration": 0.4, "scale_from": 0.5, "scale_to": 2.0, "stretch": 2.0,
		"fade": "in_out", "color": Color(0.5, 0.25, 1.0), "loop": true},
		custom_material) as GlowSpriteBlock
	assert_same(block.material, custom_material, "def.material overrides the default quad")

	block.start({})
	assert_almost_eq(block.scale.y, 0.5, 0.0001, "scale_from sets the starting radius")
	assert_almost_eq(block.scale.x, 1.0, 0.0001, "stretch widens the quad on x")
	assert_almost_eq(block.modulate.a, 0.0, 0.0001, "fade=in_out starts transparent")

	block.tick(0.2)
	assert_almost_eq(block.scale.x, block.scale.y * 2.0, 0.0001, "stretch stays a 2:1 ratio")
	assert_true(block.scale.y > 0.5, "the quad grows toward scale_to")
	assert_almost_eq(block.modulate.a, 1.0, 0.0001, "fade=in_out peaks mid-effect")
	assert_almost_eq(block.modulate.r, 0.5, 0.0001, "the colour param drives modulate")
	assert_almost_eq(block.modulate.g, 0.25, 0.0001)
	assert_almost_eq(block.modulate.b, 1.0, 0.0001)

	block.tick(1.0)
	assert_false(block.is_finished(), "a looping block keeps running past its duration")
	block.stop()
	assert_true(block.is_finished(), "stopping a looping block ends it")

	var one_shot := _setup_block(GlowSpriteBlock.new(), &"glow_sprite",
		{"duration": 0.4}) as GlowSpriteBlock
	one_shot.start({})
	one_shot.tick(0.39)
	assert_false(one_shot.is_finished(), "the duration param is honoured below the limit")
	one_shot.tick(0.02)
	assert_true(one_shot.is_finished(), "the duration param ends the one-shot")


func test_ring_block_builds_with_defaults() -> void:
	var block := _setup_block(RingBlock.new(), &"ring") as RingBlock
	assert_false(block.visible, "setup leaves the pooled block hidden")
	assert_false(block.running)

	block.start({})
	assert_true(block.running, "start arms the block")
	assert_true(block.visible, "start reveals the block")
	assert_false(block.is_finished(), "the default 0.35s ring is still alive at t=0")

	block.tick(0.2)
	assert_false(block.is_finished(), "the default ring outlives 0.2s")
	block.tick(0.2)
	assert_true(block.is_finished(), "elapsed past the default 0.35s duration finishes")

	block.reset()
	assert_false(block.running, "reset disarms the pooled block")
	assert_false(block.visible, "reset hides the pooled block")

	var disposable := RingBlock.new()
	disposable.setup(VfxBlockDef.new(), VfxProfile.for_method("forward_plus"))
	disposable.start({})
	disposable.tick(0.1)
	disposable.free()
	assert_false(is_instance_valid(disposable), "a started ring frees without leaking")


func test_ring_block_honours_params() -> void:
	var block := _setup_block(RingBlock.new(), &"ring", {
		"radius_from": 4.0, "radius_to": 40.0, "width": 2.0,
		"color": Color(0.25, 0.5, 0.75), "duration": 0.5, "segments": 12,
	}) as RingBlock
	block.start({})
	assert_true(block.running, "a ring with custom params starts")

	block.tick(0.4)
	assert_false(block.is_finished(), "the duration param keeps the ring alive at 0.4s")
	block.tick(0.11)
	assert_true(block.is_finished(), "the duration param ends the ring after 0.5s")

	block.reset()
	assert_false(block.running, "custom-param rings reset like the defaults")
	assert_false(block.visible)
