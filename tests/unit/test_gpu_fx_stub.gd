extends GutTest
## Pins the shipped stub: it must claim nothing and render nothing.
## The GPU session ticket (BACKLOG GPU-1) is the one allowed to delete this
## file when the real implementation lands.


func test_stub_is_not_implemented_and_inactive() -> void:
	var fx: GpuFx = load("res://src/gpu_fx/gpu_fx.tscn").instantiate()
	add_child_autofree(fx)
	fx.set_quality(GpuFx.Quality.ULTRA)
	assert_false(fx.is_implemented())
	assert_false(fx.is_active())
	assert_string_contains(fx.get_status().reason, "not implemented")


func test_stub_creates_no_nodes() -> void:
	var fx: GpuFx = load("res://src/gpu_fx/gpu_fx.tscn").instantiate()
	add_child_autofree(fx)
	fx.set_quality(GpuFx.Quality.ULTRA)
	fx.burst(Vector2.ZERO, Color.RED, 5000)
	fx.shockwave(Vector2.ZERO, 1.0)
	assert_eq(fx.get_child_count(), 0)
