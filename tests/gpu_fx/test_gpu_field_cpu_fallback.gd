extends GutTest


func _positions(f: GpuField) -> PackedVector2Array:
	return f.get("_pos")


func _velocities(f: GpuField) -> PackedVector2Array:
	return f.get("_vel")


func test_advance_with_zero_dt_changes_nothing() -> void:
	var f: GpuField = add_child_autofree(GpuField.new())
	var pos_before := _positions(f).duplicate()
	var vel_before := _velocities(f).duplicate()
	f.advance(0.0)
	assert_eq(_positions(f), pos_before)
	assert_eq(_velocities(f), vel_before)


func test_many_steps_stay_finite_and_within_capacity() -> void:
	var f: GpuField = add_child_autofree(GpuField.new())
	for i in 600:
		f.advance(1.0 / 60.0)
		assert_lte(f.live_count(), f.capacity())
	var non_finite := 0
	for p in _positions(f):
		if not p.is_finite():
			non_finite += 1
	for v in _velocities(f):
		if not v.is_finite():
			non_finite += 1
	assert_eq(non_finite, 0, "every live mote stays finite over 600 steps")
	assert_lte(f.live_count(), f.capacity())
	assert_gt(f.live_count(), 0)


func test_degenerate_impulses_are_harmless() -> void:
	var f: GpuField = add_child_autofree(GpuField.new())
	var center := Vector2(640, 360)
	var pos_before := _positions(f).duplicate()
	var vel_before := _velocities(f).duplicate()
	f.impulse(center, 0.0, 300.0)
	assert_eq(_positions(f), pos_before)
	assert_eq(_velocities(f), vel_before)
	f.impulse(center, 2.0, 0.0)
	assert_eq(_positions(f), pos_before)
	assert_eq(_velocities(f), vel_before)
	assert_eq(f.impulses_received, 2)


func test_far_impulse_moves_nothing() -> void:
	var f: GpuField = add_child_autofree(GpuField.new())
	var control: GpuField = add_child_autofree(GpuField.new())
	var vel_before := _velocities(f).duplicate()
	f.impulse(Vector2(-100000, -100000), 2.0, 10.0)
	assert_eq(_velocities(f), vel_before, "a far impulse leaves velocities untouched")
	for i in 5:
		f.advance(1.0 / 60.0)
		control.advance(1.0 / 60.0)
	assert_eq(_positions(f), _positions(control))
	assert_eq(_velocities(f), _velocities(control))
	assert_eq(f.impulses_received, 1)


func test_same_inputs_give_same_state() -> void:
	var a: GpuField = add_child_autofree(GpuField.new())
	var b: GpuField = add_child_autofree(GpuField.new())
	var center := Vector2(640, 360)
	for i in 120:
		a.advance(1.0 / 60.0)
		b.advance(1.0 / 60.0)
		if i == 30:
			a.impulse(center, 1.5, 250.0)
			b.impulse(center, 1.5, 250.0)
		if i == 80:
			a.impulse(Vector2(200, 500), 0.75, 180.0)
			b.impulse(Vector2(200, 500), 0.75, 180.0)
	assert_eq(_positions(a), _positions(b))
	assert_eq(_velocities(a), _velocities(b))
	assert_eq(a.live_count(), b.live_count())


func test_status_reports_cpu_backend_headless() -> void:
	var f: GpuField = add_child_autofree(GpuField.new())
	var s := f.get_status()
	for key in ["backend", "gpu_supported", "gpu_implemented", "capacity", "live", "rendering_method"]:
		assert_true(s.has(key), "status key '%s' stays present" % key)
	assert_eq(String(s.backend), "CPU")
	assert_eq(f.backend, GpuField.Backend.CPU)
	assert_false(bool(s.gpu_supported), "headless has no RenderingDevice to run the compute path")
	assert_false(bool(s.gpu_implemented))
	assert_eq(int(s.capacity), f.capacity())
	assert_eq(int(s.live), f.live_count())
