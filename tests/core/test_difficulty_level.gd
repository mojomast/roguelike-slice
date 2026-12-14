extends GutTest
## DIFF-MODES: the player difficulty is NORMAL by default, that level is the
## identity on top of DifficultyDirector, Easy and Story reduce bullet speed,
## fire rate and damage, and the choice survives a settings save/load.

const TEMP := "user://test_difficulty_level.cfg"


func before_each() -> void:
	_wipe()


func after_each() -> void:
	_wipe()


func _wipe() -> void:
	if FileAccess.file_exists(TEMP):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(TEMP))


func test_normal_multipliers_are_exactly_one() -> void:
	assert_eq(DifficultyLevel.bullet_speed(DifficultyLevel.Id.NORMAL), 1.0)
	assert_eq(DifficultyLevel.fire_rate(DifficultyLevel.Id.NORMAL), 1.0)
	assert_eq(DifficultyLevel.damage_taken(DifficultyLevel.Id.NORMAL), 1.0)
	assert_eq(DifficultyLevel.invuln_scale(DifficultyLevel.Id.NORMAL), 1.0)
	assert_eq(DifficultyLevel.telegraph_scale(DifficultyLevel.Id.NORMAL), 1.0)
	assert_eq(DifficultyLevel.telegraph_bias(DifficultyLevel.Id.NORMAL), 0.0)
	assert_eq(DifficultyLevel.scrap_mult(DifficultyLevel.Id.NORMAL), 1.0)
	assert_eq(DifficultyLevel.extra_lives(DifficultyLevel.Id.NORMAL), 0)
	assert_eq(DifficultyLevel.bonus_continues(DifficultyLevel.Id.NORMAL), 0)
	assert_true(DifficultyLevel.ranked(DifficultyLevel.Id.NORMAL))
	assert_eq(DifficultyLevel.telegraph_difficulty(2.5, DifficultyLevel.Id.NORMAL), 2.5,
		"NORMAL hands the planner the raw rank")

	var bridge := DifficultyBridge.new()
	assert_eq(bridge.level, DifficultyLevel.Id.NORMAL)
	assert_eq(bridge.bullet_speed(), 1.0)
	assert_eq(bridge.spawn_rate(), 1.0)
	assert_eq(bridge.fire_rate(), 1.0)
	assert_eq(bridge.damage_taken(), 1.0)
	assert_eq(bridge.drop_bonus(), 0.0)

	bridge.configure(true, false)
	bridge.note_kill()
	bridge.tick(1.0)
	assert_eq(bridge.bullet_speed(), bridge.director.bullet_speed_mult(),
		"NORMAL bullet speed is the director value, not a second scale")
	assert_eq(bridge.spawn_rate(), bridge.director.spawn_rate_mult(),
		"NORMAL spawn rate is the director value")
	assert_eq(bridge.drop_bonus(), bridge.director.drop_bonus())


func test_easy_and_story_reduce_bullet_speed_fire_rate_and_damage() -> void:
	var easy_speed := DifficultyLevel.bullet_speed(DifficultyLevel.Id.EASY)
	var easy_fire := DifficultyLevel.fire_rate(DifficultyLevel.Id.EASY)
	var easy_damage := DifficultyLevel.damage_taken(DifficultyLevel.Id.EASY)
	var story_speed := DifficultyLevel.bullet_speed(DifficultyLevel.Id.STORY)
	var story_fire := DifficultyLevel.fire_rate(DifficultyLevel.Id.STORY)
	var story_damage := DifficultyLevel.damage_taken(DifficultyLevel.Id.STORY)

	assert_lt(easy_speed, 1.0)
	assert_lt(easy_fire, 1.0)
	assert_lt(easy_damage, 1.0)
	assert_eq(easy_speed, 0.75)
	assert_eq(easy_fire, 0.75)
	assert_eq(easy_damage, 0.5)
	assert_lt(story_speed, easy_speed)
	assert_lt(story_fire, easy_fire)
	assert_lt(story_damage, easy_damage)
	assert_eq(story_speed, 0.6)
	assert_eq(story_fire, 0.6)
	assert_eq(story_damage, 0.25)
	assert_gt(DifficultyLevel.extra_lives(DifficultyLevel.Id.STORY), 0)
	assert_eq(DifficultyLevel.bonus_continues(DifficultyLevel.Id.STORY), 1)
	assert_false(DifficultyLevel.ranked(DifficultyLevel.Id.STORY))
	assert_false(DifficultyLevel.ranked(DifficultyLevel.Id.EASY))
	assert_true(DifficultyLevel.ranked(DifficultyLevel.Id.HARD))
	assert_lt(DifficultyLevel.telegraph_difficulty(3.0, DifficultyLevel.Id.STORY),
		DifficultyLevel.telegraph_difficulty(3.0, DifficultyLevel.Id.EASY),
		"Story asks the telegraph planner for a longer lead than Easy")

	var bridge := DifficultyBridge.new()
	bridge.set_level(DifficultyLevel.Id.EASY)
	assert_eq(bridge.bullet_speed(), easy_speed)
	assert_eq(bridge.spawn_rate(), easy_fire)
	assert_eq(bridge.fire_rate(), easy_fire)
	assert_eq(bridge.damage_taken(), easy_damage)
	bridge.set_level(DifficultyLevel.Id.STORY)
	assert_eq(bridge.bullet_speed(), story_speed)
	assert_eq(bridge.spawn_rate(), story_fire)
	assert_eq(bridge.damage_taken(), story_damage)

	bridge.configure(true, false)
	bridge.note_kill()
	bridge.tick(1.0)
	var director_speed := bridge.director.bullet_speed_mult()
	assert_almost_eq(bridge.bullet_speed(), director_speed * story_speed, 0.0001,
		"the level multiplies the director instead of replacing it")
	assert_gt(director_speed, 1.0)


func test_hard_bumps_speed_and_fire_above_one() -> void:
	assert_gt(DifficultyLevel.bullet_speed(DifficultyLevel.Id.HARD), 1.0)
	assert_gt(DifficultyLevel.fire_rate(DifficultyLevel.Id.HARD), 1.0)
	assert_lte(DifficultyLevel.bullet_speed(DifficultyLevel.Id.HARD), 1.2)
	assert_lte(DifficultyLevel.fire_rate(DifficultyLevel.Id.HARD), 1.2)
	assert_lt(DifficultyLevel.scrap_mult(DifficultyLevel.Id.HARD), 1.0)
	assert_gt(DifficultyLevel.scrap_mult(DifficultyLevel.Id.EASY), 1.0)
	assert_gt(DifficultyLevel.scrap_mult(DifficultyLevel.Id.STORY),
		DifficultyLevel.scrap_mult(DifficultyLevel.Id.EASY))


func test_scrap_and_continues_stay_exact_on_normal() -> void:
	var econ := ScrapEconomy.new()
	econ.earn(26, "loot")
	assert_eq(econ.scrap, 26, "a multiplier of 1 does not round the payout")
	econ.scrap_mult = DifficultyLevel.scrap_mult(DifficultyLevel.Id.EASY)
	econ.earn(20, "loot")
	assert_eq(econ.scrap, 26 + roundi(20.0 * 1.25))

	var rules := ContinueRules.new()
	assert_eq(rules.continue_limit, ContinueRules.MAX_CONTINUES)
	rules.continue_limit = ContinueRules.MAX_CONTINUES + DifficultyLevel.bonus_continues(DifficultyLevel.Id.STORY)
	var accepted := 0
	for i in rules.continue_limit:
		rules.on_game_over(float(i), 10)
		var result := rules.accept(float(i) + 0.25)
		if bool(result.get("ok", false)):
			accepted += 1
	assert_eq(accepted, ContinueRules.MAX_CONTINUES + 1, "Story has one continue past the stock limit")
	rules.on_game_over(50.0, 10)
	assert_false(bool(rules.accept(50.5).get("ok", false)))


func test_difficulty_persists_across_save_load() -> void:
	var saved := Settings.new()
	saved.path = TEMP
	assert_eq(saved.difficulty, DifficultyLevel.Id.NORMAL, "a new settings file is NORMAL")
	saved.difficulty = DifficultyLevel.Id.STORY
	assert_eq(saved.save(), OK)
	var loaded := Settings.new()
	loaded.path = TEMP
	loaded.difficulty = DifficultyLevel.Id.HARD
	assert_eq(loaded.load(), OK)
	assert_eq(loaded.difficulty, DifficultyLevel.Id.STORY)

	var bare := ConfigFile.new()
	bare.set_value("settings", "master_volume", 0.4)
	assert_eq(bare.save(TEMP), OK)
	var legacy := Settings.new()
	legacy.path = TEMP
	legacy.difficulty = DifficultyLevel.Id.EASY
	assert_eq(legacy.load(), OK)
	assert_eq(legacy.difficulty, DifficultyLevel.Id.NORMAL,
		"a settings file from before this key loads as NORMAL")
	legacy.difficulty = 99
	assert_eq(legacy.difficulty, DifficultyLevel.Id.HARD)
	legacy.difficulty = -3
	assert_eq(legacy.difficulty, DifficultyLevel.Id.STORY)


func test_casual_runs_are_not_ranked() -> void:
	var board := LocalLeaderboard.new()
	var placed := board.submit("daily", {
		"score": 100,
		"seed": 7,
		"depth": 2,
		"timestamp": 1,
		"name": "PILOT",
		"difficulty": "easy",
	})
	assert_eq(placed, 1, "the board can store a difficulty on a row")
	assert_eq(String(board.personal_best("daily")["difficulty"]), "easy")
	assert_false(DifficultyLevel.ranked(DifficultyLevel.from_name("story")))
	assert_false(DifficultyLevel.ranked(DifficultyLevel.from_name("easy")))
	assert_eq(DifficultyLevel.from_name("nope"), DifficultyLevel.Id.NORMAL)
