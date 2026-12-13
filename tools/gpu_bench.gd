extends Node2D

const GPU_OUTPUT_PATH := "res://captures/gpu_bench.json"
const CPU_OUTPUT_PATH := "res://captures/gpu_bench_cpu.json"
const BENCH_SIZE := Vector2i(1920, 1080)
const WARMUP_FRAMES := 60
const FRAME_BUDGET_MS := 16.7

var _field: GpuField
var _frame_stats := FrameStats.new()
var _setup_stats := FrameStats.new()
var _render_cpu_stats := FrameStats.new()
var _gpu_stats := FrameStats.new()
var _seconds := 20.0
var _mote_count := 50000
var _elapsed := 0.0
var _warmup_left := WARMUP_FRAMES
var _impulse_frame := 0
var _finished := false


func _ready() -> void:
	_parse_args()
	get_window().size = BENCH_SIZE
	RenderingServer.viewport_set_measure_render_time(get_viewport().get_viewport_rid(), true)
	_field = GpuField.new()
	_field.gpu_capacity = _mote_count
	add_child(_field)
	print("Neon Storm bench status: ", JSON.stringify(_field.get_status()))


func _process(delta: float) -> void:
	if _finished or _field == null:
		return
	var x := 320.0 + float((_impulse_frame * 97) % 640)
	var y := 180.0 + float((_impulse_frame * 53) % 360)
	_field.impulse(Vector2(x, y), 1.0, 240.0)
	_impulse_frame += 1
	if _warmup_left > 0:
		_warmup_left -= 1
		return
	_frame_stats.add_ms(delta * 1000.0)
	_setup_stats.add_ms(RenderingServer.get_frame_setup_time_cpu())
	var viewport_rid := get_viewport().get_viewport_rid()
	_render_cpu_stats.add_ms(RenderingServer.viewport_get_measured_render_time_cpu(viewport_rid))
	var render_gpu_ms := 0.0
	if _field.backend == GpuField.Backend.GPU:
		render_gpu_ms = RenderingServer.viewport_get_measured_render_time_gpu(viewport_rid)
	_gpu_stats.add_ms(render_gpu_ms)
	_elapsed += delta
	if _elapsed >= _seconds:
		_finish()


func _parse_args() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--seconds="):
			_seconds = maxf(0.1, float(arg.get_slice("=", 1)))
		elif arg.begins_with("--count="):
			_mote_count = maxi(50000, int(arg.get_slice("=", 1)))


func _finish() -> void:
	_finished = true
	set_process(false)
	var status := _field.get_status()
	var result := _frame_stats.summary()
	result["backend"] = status.backend
	result["mote_count"] = _field.live_count()
	result["capacity"] = _field.capacity()
	result["requested_mote_count"] = _mote_count
	result["gpu_supported"] = status.gpu_supported
	result["gpu_implemented"] = status.gpu_implemented
	result["rendering_method"] = status.rendering_method
	result["width"] = BENCH_SIZE.x
	result["height"] = BENCH_SIZE.y
	result["requested_seconds"] = _seconds
	result["measured_seconds"] = _elapsed
	result["impulses"] = _field.impulses_received
	result["frame_setup_time_cpu"] = _setup_stats.summary()
	result["render_time_cpu"] = _render_cpu_stats.summary()
	result["render_time_gpu"] = _gpu_stats.summary()
	var viewport_rid := get_viewport().get_viewport_rid()
	result["frame_setup_time_cpu_ms"] = RenderingServer.get_frame_setup_time_cpu()
	result["render_time_cpu_ms"] = RenderingServer.viewport_get_measured_render_time_cpu(viewport_rid)
	result["render_time_gpu_ms"] = 0.0
	if _field.backend == GpuField.Backend.GPU:
		result["render_time_gpu_ms"] = RenderingServer.viewport_get_measured_render_time_gpu(viewport_rid)
	var cpu_cost_p95_ms := _setup_stats.percentile(95.0) + _render_cpu_stats.percentile(95.0)
	var measured_cost_p95_ms := maxf(cpu_cost_p95_ms, _gpu_stats.percentile(95.0))
	result["frame_budget_ms"] = FRAME_BUDGET_MS
	result["measured_cost_p95_ms"] = measured_cost_p95_ms
	result["headroom_ms"] = FRAME_BUDGET_MS - measured_cost_p95_ms
	var output_path := GPU_OUTPUT_PATH if _field.backend == GpuField.Backend.GPU else CPU_OUTPUT_PATH
	var dir_error := DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("res://captures"))
	if dir_error != OK and dir_error != ERR_ALREADY_EXISTS:
		push_error("Could not create captures directory: %s" % error_string(dir_error))
		get_tree().quit(1)
		return
	var file := FileAccess.open(output_path, FileAccess.WRITE)
	if file == null:
		push_error("Could not write %s: %s" % [output_path, error_string(FileAccess.get_open_error())])
		get_tree().quit(1)
		return
	file.store_string(JSON.stringify(result, "\t"))
	file.close()
	print("Neon Storm bench result: ", JSON.stringify(result))
	get_tree().quit()
