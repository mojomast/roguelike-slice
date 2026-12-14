extends GutTest
## LIVE-TRAINING: the sandbox never touches a real continue, score or sector.


const SNAP := "user://test_live_training_snapshot.json"
const PROFILE := "user://test_live_training_profile.cfg"


func before_each() -> void:
	MetaShell.snapshot_path = SNAP
	_wipe()


func after_each() -> void:
	get_tree().paused = false
	MetaShell.snapshot_path = ""
	_wipe()


func test_training_is_a_sandbox_and_keeps_the_continue_snapshot() -> void:
	var saved := RunState.new(9)
	assert_eq(RunSnapshot.save(saved, SNAP), OK)
	var before := FileAccess.get_file_as_string(SNAP)
	var rc := _boot(PackedStringArray(), false)
	assert_true(rc.training_session)
	assert_eq(rc.run.run_seed, TrainingSession.SEED)
	assert_null(rc.meta)
	assert_null(rc.arcade)
	assert_true(FileAccess.file_exists(SNAP))
	assert_eq(FileAccess.get_file_as_string(SNAP), before)
	rc.free()


func test_training_does_not_save_a_snapshot_on_pause() -> void:
	var saved := RunState.new(11)
	assert_eq(RunSnapshot.save(saved, SNAP), OK)
	var before := FileAccess.get_file_as_string(SNAP)
	var rc := _boot(PackedStringArray(), false)
	await get_tree().process_frame
	get_tree().paused = true
	EventBus.pause_toggled.emit(true)
	var shell := rc.get_parent().find_child("MetaShell", true, false) as MetaShell
	assert_false(shell.save_snapshot())
	assert_eq(FileAccess.get_file_as_string(SNAP), before)
	rc.free()


func test_training_sector_has_no_track_and_no_typing_segments() -> void:
	var rc := _boot(PackedStringArray(), false)
	assert_null(rc.world.track)
	assert_eq(rc.world.stage.typing_segments.size(), 0)
	assert_true(rc.world.step_hook.is_valid())
	rc.free()


func test_first_training_ends_in_a_fresh_region_one_run() -> void:
	var rc := _boot(PackedStringArray(), false)
	rc.tutorial.skip()
	await get_tree().process_frame
	await get_tree().process_frame
	assert_false(rc.training_session)
	assert_null(rc.tutorial)
	assert_eq(rc.run.run_seed, 5)
	assert_eq(rc.run.sector, 0)
	assert_not_null(rc.meta)
	rc.free()


func test_replay_returns_to_title_without_touching_the_profile_score() -> void:
	var rc := _boot(PackedStringArray(), true)
	var played := rc.profile.runs_played
	var bests := rc.profile.bests.duplicate()
	rc.tutorial.skip()
	await get_tree().process_frame
	await get_tree().process_frame
	assert_false(rc.training_session)
	assert_eq(rc.state, RunController.State.TITLE)
	assert_eq(rc.profile.runs_played, played)
	assert_eq(rc.profile.bests, bests)
	rc.free()


func test_lesson_progress_round_trips_on_the_profile() -> void:
	var profile := Profile.new()
	profile.path = PROFILE
	assert_true(profile.note_lesson("dash"))
	assert_false(profile.note_lesson("dash"))
	assert_eq(profile.save(), OK)
	var loaded := Profile.load_from(PROFILE)
	assert_true(loaded.has_lesson("dash"))
	assert_false(loaded.has_lesson("parry"))


func test_drill_runs_only_the_chosen_lesson() -> void:
	var rc := _boot(PackedStringArray(["parry"]), true)
	assert_true(rc.tutorial.drill)
	assert_eq(rc.tutorial.flow.step_count(), 1)
	assert_eq(rc.tutorial.current_lesson(), "parry")
	rc.free()


func test_skip_and_replay_lesson_move_the_flow() -> void:
	var rc := _boot(PackedStringArray(), true)
	assert_eq(rc.tutorial.current_lesson(), "move")
	rc.tutorial.skip_lesson()
	assert_eq(rc.tutorial.current_lesson(), "shoot")
	rc.tutorial.replay_lesson()
	assert_eq(rc.tutorial.current_lesson(), "shoot")
	var pause := rc.get_parent().get_node("UI/PauseMenu") as PauseMenu
	get_tree().paused = true
	EventBus.pause_toggled.emit(true)
	assert_true(pause.skip_lesson_button.visible)
	assert_true(pause.replay_lesson_button.visible)
	assert_true(pause.end_training_button.visible)
	rc.free()


func _boot(lessons: PackedStringArray, seen: bool) -> RunController:
	var main := preload("res://src/core/main.tscn").instantiate()
	add_child(main)
	var rc := main.get_node("RunController") as RunController
	rc.profile = Profile.new()
	rc.profile.path = PROFILE
	rc.profile.tutorial_seen = seen
	rc.tutorial_lessons = lessons
	rc.tutorial_pending = true
	rc.world.set_physics_process(false)
	rc.start_run(5)
	return rc


func _wipe() -> void:
	for path in [SNAP, PROFILE]:
		if FileAccess.file_exists(path):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
