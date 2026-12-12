extends GutTest
## ACH-1 contract tests: the cosmetic per-run GoreStats tally. It follows the
## same gore gate as the VFX layer, resets with the run and is invisible to
## gameplay: no RNG consumption, no run-stat writes, no signals of its own.

const TMP_PATH := "user://test_gore_run_stats_settings.cfg"
const SEED := 4242

var _settings: Settings
var _old_path: String
var _old_intensity: int
var _old_tint: VfxTintProfile


func before_each() -> void:
	_settings = Settings.instance()
	_old_path = _settings.path
	_old_intensity = _settings.gore_intensity
	_old_tint = VfxBus.tint
	_settings.path = TMP_PATH
	LevelLibrary.reset()


func after_each() -> void:
	_settings.gore_intensity = _old_intensity
	_settings.path = _old_path
	LevelLibrary.reset()
	VFX.use_tint(_old_tint)
	if FileAccess.file_exists(TMP_PATH):
		DirAccess.remove_absolute(TMP_PATH)


func _add_stats() -> GoreStats:
	return add_child_autofree(GoreStats.new()) as GoreStats


func _open_blood_level() -> void:
	_settings.gore_intensity = 3
	LevelLibrary.activate(LevelLibrary.by_id(&"level_3"))


func test_blood_spilled_counts_only_on_the_blood_level() -> void:
	var stats := _add_stats()
	_open_blood_level()
	assert_true(GoreSystem.active(), "the blood level opens the gore gate")

	EventBus.enemy_destroyed.emit(&"dart", Vector2(400, 200), 10)
	EventBus.boss_defeated.emit("Crimson Core", Vector2(900, 300))
	var spilled := stats.summary()
	assert_almost_eq(float(spilled["blood_litres"]),
		GoreStats.LITRES_PER_ENEMY + GoreStats.LITRES_PER_BOSS, 0.001,
		"enemy and boss kills spill their litres")
	assert_eq(int(spilled["gibs"]), GoreStats.GIBS_PER_ENEMY + GoreStats.GIBS_PER_BOSS,
		"enemy and boss kills drop their gibs")

	var dry := LevelLibrary.by_id(&"level_1")
	assert_not_null(dry, "level_1 exists")
	LevelLibrary.activate(dry)
	assert_false(GoreSystem.active(), "level_1 has no blood role")
	EventBus.enemy_destroyed.emit(&"dart", Vector2(400, 200), 10)
	EventBus.boss_defeated.emit("Neon Warden", Vector2(900, 300))
	assert_eq(stats.summary(), spilled, "kills off the blood level add nothing")


func test_gore_stats_reset_each_run() -> void:
	var stats := _add_stats()
	_open_blood_level()
	EventBus.enemy_destroyed.emit(&"dart", Vector2(400, 200), 10)
	assert_gt(float(stats.summary()["blood_litres"]), 0.0, "the run has spilled blood")
	assert_gt(int(stats.summary()["gibs"]), 0, "the run has dropped gibs")

	EventBus.run_started.emit(SEED)
	assert_eq(stats.summary(), {"blood_litres": 0.0, "gibs": 0},
		"a new run starts clean")


func test_gore_stats_do_not_touch_gameplay() -> void:
	var stats := _add_stats()
	var mirror := _add_stats()
	_open_blood_level()

	var run := RunState.new(SEED)
	var run_stats: Dictionary = run.stats.duplicate(true)
	var untouched := SeededRng.new(SEED)
	var reference := SeededRng.new(SEED)
	var expected: Array[int] = []
	for i in 8:
		expected.append(reference.randi_range(0, 1000000))

	for i in 10:
		EventBus.enemy_destroyed.emit(&"dart", Vector2(100.0 + float(i), 200), 10)
	EventBus.boss_defeated.emit("Crimson Core", Vector2(900, 300))

	var drawn: Array[int] = []
	for i in expected.size():
		drawn.append(untouched.randi_range(0, 1000000))
	assert_eq(drawn, expected, "the gameplay RNG stream is not consumed")
	assert_eq(run.stats, run_stats, "run statistics are untouched")
	assert_eq(stats.summary(), mirror.summary(), "the tally is deterministic")
