extends GutTest

const Util := preload("res://tests/vfx/vfx_test_util.gd")


func test_smoke_trail_records_history_and_drains_after_stop() -> void:
	var bus: VfxBus = add_child_autofree(VfxBus.new())
	var target: Node2D = add_child_autofree(Node2D.new())
	var h := bus.attach(&"missile_trail", target)
	var inst: VfxInstance = null
	for c in bus.get_children():
		if c is VfxInstance and (c as VfxInstance).active:
			inst = c
	var trail: LineTrailBlock = null
	for b in inst.blocks:
		if b is LineTrailBlock:
			trail = b
	for i in 60:
		target.position += Vector2(6, 1)
		Util.tick_all(bus, 1.0 / 60.0)
	var max_points: int = int(bus.get_def(&"missile_trail").blocks[0].params.points)
	assert_eq(trail.history_size(), max_points)
	bus.stop(h)
	Util.tick_all(bus, 0.25)
	assert_lt(trail.history_size(), max_points, "trail shrinks once the missile is gone")
