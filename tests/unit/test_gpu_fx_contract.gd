extends GutTest
## Interface contract for the cloud-GPU module. Any implementation (stub or
## Neon Overdrive) must pass this file unchanged.

const STATUS_KEYS := ["implemented", "active", "quality", "rendering_method", "adapter", "reason"]


func _make() -> GpuFx:
	var scene: PackedScene = load("res://src/gpu_fx/gpu_fx.tscn")
	var fx: GpuFx = scene.instantiate()
	add_child_autofree(fx)
	return fx


func test_scene_root_is_a_gpu_fx() -> void:
	assert_true(_make() is GpuFx)


func test_status_reports_all_keys() -> void:
	var status := _make().get_status()
	for key in STATUS_KEYS:
		assert_true(status.has(key), "status has %s" % key)


func test_inactive_status_explains_why() -> void:
	var fx := _make()
	if not fx.is_active():
		assert_ne(fx.get_status().reason, "")


func test_quality_off_is_never_active() -> void:
	var fx := _make()
	fx.set_quality(GpuFx.Quality.OFF)
	assert_false(fx.is_active())


func test_hooks_accept_calls_in_any_state() -> void:
	var fx := _make()
	for q in [GpuFx.Quality.OFF, GpuFx.Quality.HIGH]:
		fx.set_quality(q)
		fx.shockwave(Vector2(640, 360), 1.0)
		fx.burst(Vector2(640, 360), Color.WHITE, 1000)
		fx.set_intensity(0.5)
	assert_true(true, "no errors raised")


func test_renderer_check_is_honest() -> void:
	assert_eq(GpuFx.renderer_supported(),
		RenderingServer.get_current_rendering_method() == GpuFx.REQUIRED_RENDERING_METHOD)
