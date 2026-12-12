extends GutTest
## Profile persistence: round-trip, one-time discoveries, bests per mode, and
## bot runs never writing. Every test uses a temp file, never user://profile.cfg.

const TEMP := "user://test_profile_meta.cfg"

var _saved_default := ""


func before_each() -> void:
	_saved_default = Profile.default_path
	Profile.default_path = TEMP
	_wipe()


func after_each() -> void:
	_wipe()
	Profile.default_path = _saved_default


func _wipe() -> void:
	if FileAccess.file_exists(TEMP):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(TEMP))


func test_new_profile_has_defaults() -> void:
	var p := Profile.load_from(TEMP)
	assert_eq(p.discovered_count(), 0)
	assert_eq(p.highest_pressure_cleared, -1)
	assert_eq(p.max_selectable_pressure(), 0)
	assert_eq(p.best("normal"), 0)


func test_round_trip_keeps_everything() -> void:
	var p := Profile.load_from(TEMP)
	p.discover(&"boomstick")
	p.discover(&"supernova")
	p.fusions_ignited = 5
	p.record_run("pressure_2", 4200, true, 2)
	p.record_run("daily", 900, false, 0, "20261212")
	assert_eq(p.save(), OK)
	var q := Profile.load_from(TEMP)
	assert_eq(q.discovered, PackedStringArray(["boomstick", "supernova"]))
	assert_eq(q.fusions_ignited, 5)
	assert_eq(q.best("pressure_2"), 4200)
	assert_eq(q.best("daily"), 900)
	assert_eq(q.daily_best("20261212"), 900)
	assert_eq(q.highest_pressure_cleared, 2)
	assert_eq(q.runs_played, 2)
	assert_eq(q.runs_won, 1)
	assert_eq(q.max_selectable_pressure(), 3)


func test_discovery_counts_once() -> void:
	var p := Profile.load_from(TEMP)
	assert_true(p.discover(&"boomstick"))
	assert_false(p.discover(&"boomstick"))
	assert_false(p.discover(&""))
	assert_eq(p.discovered_count(), 1)


func test_bests_are_per_mode() -> void:
	var p := Profile.load_from(TEMP)
	assert_true(p.record_run("normal", 1000, false, 0))
	assert_false(p.record_run("normal", 800, false, 0), "lower score is not a best")
	assert_true(p.record_run("pressure_1", 500, false, 1), "each mode keeps its own best")
	assert_true(p.record_run("normal", 1001, false, 0))
	assert_eq(p.best("normal"), 1001)
	assert_eq(p.best("pressure_1"), 500)
	assert_eq(p.highest_pressure_cleared, -1, "losses unlock nothing")


func test_daily_wins_do_not_climb_the_pressure_ladder() -> void:
	var p := Profile.load_from(TEMP)
	p.record_run("daily", 300, true, 0, "20261212")
	assert_eq(p.highest_pressure_cleared, -1)
	p.record_run("normal", 300, true, 0)
	assert_eq(p.highest_pressure_cleared, 0)
	assert_eq(p.max_selectable_pressure(), 1)


func test_read_only_profile_never_writes() -> void:
	var p := Profile.load_from(TEMP)
	p.read_only = true
	p.discover(&"boomstick")
	assert_ne(p.save(), OK)
	assert_false(FileAccess.file_exists(TEMP))


func test_autoplay_run_controller_leaves_the_profile_alone() -> void:
	var main: Node = add_child_autofree(preload("res://src/core/main.tscn").instantiate())
	var rc: RunController = main.get_node("RunController")
	rc.autoplay = true
	rc.profile.read_only = true
	EventBus.start_requested.emit(5)
	watch_signals(EventBus)
	EventBus.fusion_ignited.emit(&"boomstick", Vector2.ZERO)
	rc._end_run(true)
	assert_signal_not_emitted(EventBus, "fusion_discovered")
	assert_signal_not_emitted(EventBus, "new_best")
	assert_false(FileAccess.file_exists(TEMP), "bot runs never write the profile")
	main.get_tree().paused = false


func test_human_run_records_discovery_and_best() -> void:
	var main: Node = add_child_autofree(preload("res://src/core/main.tscn").instantiate())
	var rc: RunController = main.get_node("RunController")
	rc.autoplay = false
	rc.profile.read_only = false
	EventBus.start_requested.emit(5)
	watch_signals(EventBus)
	EventBus.fusion_ignited.emit(&"boomstick", Vector2.ZERO)
	EventBus.fusion_ignited.emit(&"boomstick", Vector2.ZERO)
	assert_signal_emit_count(EventBus, "fusion_discovered", 1)
	rc.run.score = 0
	rc.world.score.score = 1234
	rc._on_sector_finished(false)
	assert_signal_emitted_with_parameters(EventBus, "new_best", [1234, "normal"])
	var stats: Dictionary = get_signal_parameters(EventBus, "run_ended")[1]
	assert_true(bool(stats.new_best))
	assert_eq((stats.discovered as Array).size(), 1)
	var saved := Profile.load_from(TEMP)
	assert_true(saved.is_discovered(&"boomstick"))
	assert_eq(saved.best("normal"), 1234)
	assert_eq(saved.runs_played, 1)
	main.get_tree().paused = false
