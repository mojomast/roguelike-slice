extends GutTest

const GPU_BENCH := preload("res://tools/gpu_bench.gd")
const TEMP_OUTPUT_DIR := "user://neon_storm_review_fixes_bench"


class FailingCompute:
	extends GpuFieldCompute

	func initialize(_mote_count: int, _field: Rect2, _cool_color: Color, _warm_color: Color) -> bool:
		initialization_error = "injected compute initialization failure"
		return false


func _gpu_supported() -> bool:
	return true


func _make_failing_compute() -> GpuFieldCompute:
	return FailingCompute.new()


func test_failed_gpu_init_reports_status_and_falls_back() -> void:
	var field := GpuField.new()
	field.set("_gpu_support_probe", _gpu_supported)
	field.set("_compute_factory", _make_failing_compute)
	add_child_autofree(field)
	var status := field.get_status()
	assert_true(bool(status.gpu_supported))
	assert_eq(String(status.backend), "gpu_failed")
	assert_true(bool(status.gpu_init_failed))
	assert_true(bool(status.cpu_fallback))
	assert_eq(String(status.gpu_initialization_error), "injected compute initialization failure")
	assert_eq(field.backend, GpuField.Backend.CPU)
	assert_eq(field.capacity(), GpuField.CPU_CAPACITY)
	assert_eq(field.live_count(), GpuField.CPU_CAPACITY)
	assert_false(field.gpu_implemented())
	assert_null(field.get("_compute"))


func test_bench_writes_separate_files_per_backend() -> void:
	var results: Array[Dictionary] = [
		{"backend": "GPU", "rendering_method": "forward_plus", "marker": "gpu_forward_plus"},
		{"backend": "GPU", "rendering_method": "mobile", "marker": "gpu_mobile"},
		{"backend": "CPU", "rendering_method": "gl_compatibility", "marker": "cpu_compatibility"},
		{"backend": "CPU", "rendering_method": "forward_plus", "marker": "cpu_forward_plus"},
		{"backend": "gpu_failed", "rendering_method": "forward_plus", "marker": "gpu_failed"},
	]
	var paths: Array[String] = []
	for result in results:
		var path: String = GPU_BENCH.write_result(result, TEMP_OUTPUT_DIR)
		assert_false(path.is_empty())
		paths.append(path)
	var unique_paths := {}
	for path in paths:
		unique_paths[path] = true
		assert_true(FileAccess.file_exists(path))
	assert_eq(unique_paths.size(), results.size(), "each backend/renderer pair owns a separate JSON file")
	for i in results.size():
		var decoded: Variant = JSON.parse_string(FileAccess.get_file_as_string(paths[i]))
		assert_typeof(decoded, TYPE_DICTIONARY)
		if decoded is Dictionary:
			assert_eq(String(decoded.get("marker", "")), String(results[i]["marker"]))
		DirAccess.remove_absolute(paths[i])
	DirAccess.remove_absolute(TEMP_OUTPUT_DIR)


func test_pass_metric_not_frame_time() -> void:
	var step_stats := FrameStats.new()
	step_stats.add_ms(2.0)
	step_stats.add_ms(4.0)
	step_stats.add_ms(3.0)
	var frame_stats := FrameStats.new()
	frame_stats.add_ms(16.6)
	frame_stats.add_ms(16.7)
	frame_stats.add_ms(16.8)
	var metric: float = GPU_BENCH.pass_metric_p95_ms(step_stats)
	assert_almost_eq(metric, 4.0, 0.0001)
	assert_almost_eq(frame_stats.percentile(95.0), 16.8, 0.0001)
	assert_ne(metric, frame_stats.percentile(95.0), "vsync-limited frame time is not the pass metric")


func test_gpu_render_time_enabled_when_gpu() -> void:
	var measurements: Array[bool] = []
	var setter := func(_viewport_rid: RID, enabled: bool) -> void:
		measurements.append(enabled)
	var enabled: bool = GPU_BENCH.enable_gpu_render_time(GpuField.Backend.GPU, RID(), setter)
	assert_true(enabled)
	assert_eq(measurements, [true])
	var cpu_enabled: bool = GPU_BENCH.enable_gpu_render_time(GpuField.Backend.CPU, RID(), setter)
	assert_false(cpu_enabled)
	assert_eq(measurements.size(), 1, "CPU fallback does not request GPU render timing")
