extends GutTest
## Trails: the MultiMesh ribbon's fixed ring buffer and the pooled sprite
## afterimage. These drive the blocks directly so the checks stay headless.

const Util := preload("res://tests/vfx/vfx_test_util.gd")


func test_ribbon_ring_buffer_wraps_without_alloc() -> void:
	var bus: VfxBus = add_child_autofree(VfxBus.new())
	var target: Node2D = add_child_autofree(Node2D.new())
	var handle := bus.attach(&"missile_ribbon", target)
	assert_ne(handle, 0, "missile_ribbon attaches")
	var ribbon: RibbonTrailBlock = _block_of(bus, handle)
	assert_not_null(ribbon, "instance builds a ribbon_trail block")
	var capacity := ribbon.capacity()
	assert_gte(capacity, 16, "ring holds a useful number of points")
	var allocations := ribbon.allocation_count()
	for i in capacity + 16:
		ribbon.record_at(Vector2(float(i), 1.0))
	assert_eq(ribbon.point_count(), capacity, "ring wraps at capacity")
	assert_gt(ribbon.total_recorded(), capacity, "more points were written than fit")
	assert_eq(ribbon.allocation_count(), allocations, "no allocation after warm-up")
	assert_eq(ribbon.point_at(capacity - 1), Vector2(float(capacity + 15), 1.0),
		"newest point is the last one written")


func test_afterimage_fades() -> void:
	var bus: VfxBus = add_child_autofree(VfxBus.new())
	var target: Node2D = add_child_autofree(Node2D.new())
	var sprite := Sprite2D.new()
	var image := Image.create(8, 8, false, Image.FORMAT_RGBA8)
	image.fill(Color.WHITE)
	sprite.texture = ImageTexture.create_from_image(image)
	target.add_child(sprite)
	var handle := bus.attach(&"ship_afterimage", target, {"sprite": sprite})
	assert_ne(handle, 0, "ship_afterimage attaches")
	var after: AfterimageBlock = _block_of(bus, handle)
	assert_not_null(after, "instance builds an afterimage block")
	Util.tick_all(bus, after.interval() + 0.02)
	assert_gt(after.total_spawned(), 0, "active afterimage spawns copies")
	bus.stop(handle)
	var early := after.peak_alpha()
	assert_gt(early, 0.0, "copies start visible")
	Util.tick_all(bus, after.ghost_lifetime() * 0.5)
	var mid := after.peak_alpha()
	assert_lt(mid, early, "copies fade with age")
	Util.tick_all(bus, after.ghost_lifetime() + 0.1)
	assert_eq(after.ghost_count(), 0, "faded copies are pooled for reuse")


func test_new_trail_defs_use_known_blocks() -> void:
	for id: StringName in [&"missile_ribbon", &"ship_afterimage"]:
		assert_true(VFX.has_def(id), "%s is registered" % id)
		var def: VfxDef = VFX.get_def(id)
		assert_not_null(def, "%s loads" % id)
		for b: VfxBlockDef in def.blocks:
			assert_true(VfxBlocks.has(b.block), "%s uses known block %s" % [id, b.block])
			assert_eq(VfxBlocks.validate(b), PackedStringArray(),
				"%s / %s params validate" % [id, b.block])


func _block_of(bus: VfxBus, handle: int) -> VfxBlock:
	var slot := handle / 65536 - 1
	if slot < 0 or slot >= bus.get_children().size():
		return null
	var inst := bus.get_child(slot) as VfxInstance
	if inst == null:
		return null
	for b in inst.blocks:
		if b is RibbonTrailBlock or b is AfterimageBlock:
			return b
	return null
