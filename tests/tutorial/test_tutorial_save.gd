extends GutTest
## The training flag lives on the profile, a skip writes it, and the page fits
## a 1280x720 view.

const TEMP := "user://test_tutorial_seen.cfg"
const CLASSIC := preload("res://data/power_bar/classic.tres")


func after_each() -> void:
	if FileAccess.file_exists(TEMP):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(TEMP))


func test_new_profile_has_not_seen_the_tutorial() -> void:
	var fresh := Profile.load_from(TEMP)
	assert_false(fresh.tutorial_seen)
	assert_eq(fresh.save(), OK)
	var bare := ConfigFile.new()
	bare.load(TEMP)
	assert_false(bool(bare.get_value("profile", "tutorial_seen", true)))


func test_tutorial_seen_round_trips_and_old_saves_stay_unseen() -> void:
	var profile := Profile.new()
	profile.path = TEMP
	profile.tutorial_seen = true
	profile.discover(&"boomstick")
	assert_eq(profile.save(), OK)
	var loaded := Profile.load_from(TEMP)
	assert_true(loaded.tutorial_seen)
	assert_true(loaded.is_discovered(&"boomstick"))
	var legacy := ConfigFile.new()
	legacy.set_value("profile", "runs_played", 3)
	var legacy_path := "user://test_tutorial_legacy.cfg"
	legacy.save(legacy_path)
	var old := Profile.load_from(legacy_path)
	assert_false(old.tutorial_seen, "a save from before training is not forced through it")
	assert_eq(old.runs_played, 3)
	DirAccess.remove_absolute(ProjectSettings.globalize_path(legacy_path))


func test_skip_remembers_the_training_and_releases_the_sector() -> void:
	var main: Node = add_child_autofree(preload("res://src/core/main.tscn").instantiate())
	var rc: RunController = main.get_node("RunController")
	rc.profile = Profile.new()
	rc.profile.path = TEMP
	rc.profile.tutorial_seen = false
	rc.tutorial_pending = true
	rc.start_run(5)
	assert_not_null(rc.tutorial, "training attaches on the first sector")
	assert_true(rc.world.step_hook.is_valid(), "the stage director waits out the lesson")
	rc.tutorial.skip()
	assert_true(rc.profile.tutorial_seen)
	var saved := Profile.load_from(TEMP)
	assert_true(saved.tutorial_seen, "the flag is on disk, so the next launch does not force it")
	assert_false(rc.world.step_hook.is_valid(), "region 1's director is free to run")
	assert_null(rc.tutorial)


func test_autoplay_does_not_enter_training() -> void:
	var main: Node = add_child_autofree(preload("res://src/core/main.tscn").instantiate())
	var rc: RunController = main.get_node("RunController")
	rc.autoplay = true
	rc.tutorial_pending = true
	rc.start_run(6)
	assert_null(rc.tutorial)
	assert_false(rc.world.step_hook.is_valid())


func test_how_to_play_close_stays_inside_720() -> void:
	var viewport := SubViewport.new()
	viewport.size = Vector2i(1280, 720)
	add_child_autofree(viewport)
	var page := HowToPlay.new()
	viewport.add_child(page)
	page.open(CLASSIC)
	for _frame in 3:
		await get_tree().process_frame
	page.size = Vector2(1280, 720)
	assert_true(page.visible)
	assert_gt(page.section_count(), 5)
	var rect := page.close_button.get_global_rect()
	assert_gt(rect.size.y, 1.0, "close is laid out")
	assert_true(rect.position.x >= 0.0 and rect.end.x <= 1280.0)
	assert_true(rect.position.y >= 0.0 and rect.end.y <= 720.0)
	page.close()
	assert_false(page.visible)


func test_replay_starts_training_again_after_it_was_seen() -> void:
	var flow := TutorialFlow.new()
	flow.start(TutorialCatalog.steps(), 0.0)
	flow.skip()
	flow.start(TutorialCatalog.steps(), 0.0)
	assert_eq(flow.status, TutorialFlow.ACTIVE)
	assert_eq(flow.step_number(), 1, "the title can run the lesson again")
