extends GutTest
## Smoke tests for developer tool scripts that have no coverage.
## These only load the scripts and check their pure constants/defaults; no tool
## main flow runs, so nothing writes files or needs a GPU/window.

const PRINT_TRACK_SPEC_PATH := "res://tools/print_track_spec.gd"
const VALIDATE_SKIN_PATH := "res://tools/validate_skin.gd"
const GPU_BENCH_PATH := "res://tools/gpu_bench.gd"


func test_print_track_spec_loads() -> void:
	var script := load(PRINT_TRACK_SPEC_PATH) as Script
	assert_not_null(script, "print_track_spec.gd should load as a Script")
	assert_true(script.can_instantiate(), "print_track_spec.gd should parse cleanly")


func test_print_track_spec_default_track_loads() -> void:
	var script := load(PRINT_TRACK_SPEC_PATH) as Script
	assert_not_null(script, "print_track_spec.gd should load")
	var constants := script.get_script_constant_map()
	var default_path := String(constants.get("DEFAULT", ""))
	assert_ne(default_path, "", "print_track_spec.gd should expose a DEFAULT track")
	var track := load(default_path) as LevelTrackDef
	assert_not_null(track, "the DEFAULT track should load as a LevelTrackDef")
	assert_gt(track.art_spec().size(), 0, "the default track should owe at least one art file")


func test_validate_skin_loads() -> void:
	var script := load(VALIDATE_SKIN_PATH) as Script
	assert_not_null(script, "validate_skin.gd should load as a Script")
	assert_true(script.can_instantiate(), "validate_skin.gd should parse cleanly")


func test_gpu_bench_loads() -> void:
	var script := load(GPU_BENCH_PATH) as Script
	assert_not_null(script, "gpu_bench.gd should load as a Script")
	assert_true(script.can_instantiate(), "gpu_bench.gd should parse cleanly")


func test_gpu_bench_constants() -> void:
	var script := load(GPU_BENCH_PATH) as Script
	assert_not_null(script, "gpu_bench.gd should load")
	var constants := script.get_script_constant_map()
	assert_eq(constants.get("BENCH_SIZE", Vector2i.ZERO), Vector2i(1920, 1080))
	assert_eq(int(constants.get("WARMUP_FRAMES", -1)), 60)
	assert_almost_eq(float(constants.get("FRAME_BUDGET_MS", 0.0)), 16.7, 0.0001)
	assert_eq(String(constants.get("GPU_OUTPUT_PATH", "")), "res://captures/gpu_bench.json")
	assert_eq(String(constants.get("CPU_OUTPUT_PATH", "")), "res://captures/gpu_bench_cpu.json")
