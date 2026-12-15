extends GutTest

const PROFILE := "user://test_bb37_practice.cfg"


func before_each() -> void:
	_cleanup()


func after_each() -> void:
	_cleanup()


func _cleanup() -> void:
	for path: String in [PROFILE, PROFILE + ".bosses"]:
		if FileAccess.file_exists(path):
			DirAccess.remove_absolute(path)


func test_encounters_are_per_profile_and_read_only_does_not_unlock() -> void:
	var profile := Profile.load_from(PROFILE)
	var boss := LevelLibrary.for_sector(0).stage.boss
	profile.read_only = true
	BossPractice.remember(profile, boss)
	assert_true(BossPractice.roster(profile).is_empty())
	profile.read_only = false
	BossPractice.remember(profile, boss)
	BossPractice.remember(profile, boss)
	var roster := BossPractice.roster(Profile.load_from(PROFILE))
	assert_eq(roster.size(), 1)
	assert_eq(roster[0].target.id, boss.id)
	assert_true(profile.unlock_ids.is_empty())


func test_practice_retries_and_exits_without_posting_or_leaking_score() -> void:
	var main := preload("res://src/core/main.tscn").instantiate()
	add_child_autofree(main)
	var rc := main.get_node("RunController") as RunController
	rc.profile = Profile.load_from(PROFILE)
	var boss := LevelLibrary.for_sector(0).stage.boss
	assert_false(rc.start_practice(boss.id, 0, 1.0, true))
	BossPractice.remember(rc.profile, boss)
	assert_false(rc.start_practice(boss.id, boss.phases.size(), 1.0, true))
	assert_false(rc.start_practice(boss.id, 0, 0.0, true))
	var phase := boss.phases.size() - 1
	var world := rc.world
	world.score.score = 41
	watch_signals(EventBus)
	assert_true(rc.start_practice(boss.id, phase, 0.5, true))
	assert_true(rc.training_session)
	assert_false(rc._score_is_ranked(true))
	assert_eq(world.boss.def, boss)
	assert_almost_eq(world.boss.health().fraction(), boss.phases[phase].starts_below, 0.001)
	world.lives = 2
	world.ctx.bullet_speed_scale = 1.2
	world.step_hook.call(1.0 / 60.0, 1)
	assert_eq(world.lives, 3)
	assert_almost_eq(world.ctx.bullet_speed_scale, 0.6, 0.001)
	world.score.score = 99999
	EventBus.fusion_ignited.emit(&"test", Vector2.ZERO)
	EventBus.restart_requested.emit()
	assert_eq(world.score.score, 0)
	assert_eq(rc.practice.phase, phase)
	world.sector_finished.emit(true)
	rc.return_to_title()
	assert_false(rc.training_session)
	assert_null(rc.practice)
	assert_eq(world.score.score, 41)
	assert_false(world.step_hook.is_valid())
	assert_eq(rc.profile.fusions_ignited, 0)
	assert_eq(rc.profile.runs_played, 0)
	assert_signal_not_emitted(EventBus, "run_ended")
	assert_signal_not_emitted(EventBus, "sector_cleared")
