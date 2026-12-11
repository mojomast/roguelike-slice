extends GutTest


func test_cpu_backend_in_headless_and_honest_status() -> void:
	var f: GpuField = add_child_autofree(GpuField.new())
	assert_eq(f.backend, GpuField.Backend.CPU)
	assert_eq(f.live_count(), GpuField.CPU_CAPACITY)
	var s := f.get_status()
	assert_false(bool(s.gpu_implemented), "compute path is a stub until the cloud GPU ticket lands")
	assert_eq(String(s.backend), "CPU")


func test_impulse_pushes_motes_outward() -> void:
	var f: GpuField = add_child_autofree(GpuField.new())
	var center := Vector2(640, 360)
	EventBus.field_impulse.emit(center, 2.0, 300.0)
	assert_eq(f.impulses_received, 1)
	var pos: PackedVector2Array = f.get("_pos")
	var vel: PackedVector2Array = f.get("_vel")
	var outward := 0
	var inward := 0
	for i in pos.size():
		if pos[i].distance_to(center) < 280.0 and vel[i].length() > 1.0:
			if vel[i].dot(pos[i] - center) > 0.0:
				outward += 1
			else:
				inward += 1
	assert_gt(outward, 10)
	assert_eq(inward, 0)


func test_frame_stats_percentiles() -> void:
	var s := FrameStats.new()
	for i in 100:
		s.add_ms(float(i + 1))
	assert_almost_eq(s.percentile(95.0), 95.0, 1.0)
	assert_false(s.within_budget(16.7))
