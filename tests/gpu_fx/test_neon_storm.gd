extends GutTest


func test_falls_back_to_cpu_without_rendering_device() -> void:
	if GpuField.gpu_supported():
		pending("requires a headless or Compatibility run without a RenderingDevice")
		return
	var field: GpuField = add_child_autofree(GpuField.new())
	assert_eq(field.backend, GpuField.Backend.CPU)
	assert_eq(field.capacity(), GpuField.CPU_CAPACITY)
	assert_eq(field.live_count(), GpuField.CPU_CAPACITY)
	assert_false(field.gpu_implemented())
	assert_null(field.get("_compute"))


func test_impulse_semantics_match_cpu() -> void:
	if not GpuField.gpu_supported():
		pending("RenderingDevice is not available")
		return
	var compute := GpuFieldCompute.new()
	var initialized := compute.initialize(128, GpuField.FIELD, Palette.PLAYER, Palette.GOLD)
	assert_true(initialized, compute.initialization_error)
	if not initialized:
		return
	var rd: RenderingDevice = compute.get("_rd")
	var pos_buffer: RID = compute.get("_pos_buffer")
	var vel_buffer: RID = compute.get("_vel_buffer")
	var depth_buffer: RID = compute.get("_depth_buffer")
	rd.sync()
	var positions := rd.buffer_get_data(pos_buffer).to_vector2_array()
	var depths := rd.buffer_get_data(depth_buffer).to_float32_array()
	var center := Vector2(640.0, 360.0)
	var strength := 2.0
	var radius := 300.0
	compute.impulse(center, strength, radius)
	compute.advance(0.0)
	rd.sync()
	var actual := rd.buffer_get_data(vel_buffer).to_vector2_array()
	for i in positions.size():
		var expected := Vector2.ZERO
		var d := positions[i] - center
		var l2 := d.length_squared()
		var r2 := radius * radius
		if l2 < r2 and l2 > 0.01:
			var k := (1.0 - l2 / r2) * strength * 420.0 * (0.5 + depths[i])
			expected = d.normalized() * k
		assert_true(actual[i].distance_to(expected) < 0.03, "mote %d: %s != %s" % [i, actual[i], expected])
	compute.shutdown()


func test_status_reports_backend() -> void:
	if not GpuField.gpu_supported():
		pending("RenderingDevice is not available")
		return
	var field: GpuField = add_child_autofree(GpuField.new())
	var status := field.get_status()
	assert_eq(field.backend, GpuField.Backend.GPU, "a supported RenderingDevice must select the GPU backend")
	assert_eq(String(status.backend), GpuField.Backend.keys()[field.backend])
	assert_true(bool(status.gpu_supported))
	assert_true(bool(status.gpu_implemented))
	assert_eq(bool(status.gpu_implemented), field.gpu_implemented())
	assert_eq(int(status.capacity), field.capacity())
	assert_eq(int(status.live), field.live_count())
	assert_eq(String(status.rendering_method), str(RenderingServer.get_current_rendering_method()))
	assert_gte(field.live_count(), 50000)
	var compute: GpuFieldCompute = field.get("_compute")
	assert_not_null(compute)
	if compute != null:
		assert_not_null(compute.output_texture())


func test_backend_is_gpu_when_device_available() -> void:
	if not GpuField.gpu_supported():
		pending("RenderingDevice is not available")
		return
	var field: GpuField = add_child_autofree(GpuField.new())
	assert_eq(field.backend, GpuField.Backend.GPU, "GPU initialization failed on a supported RenderingDevice")
	assert_true(field.gpu_implemented())
	var compute: GpuFieldCompute = field.get("_compute")
	assert_not_null(compute)
	if compute != null:
		assert_true(compute.is_ready())
