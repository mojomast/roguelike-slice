extends GutTest
## Continues, score extends, the bonus rush and side objectives are on the
## live run. A final-boss escape stays a loss and never opens a continue.


const MAIN := preload("res://src/core/main.tscn")
const TEMP := "user://test_run_arcade.cfg"


func after_each() -> void:
	if FileAccess.file_exists(TEMP):
		DirAccess.remove_absolute(TEMP)
	if FileAccess.file_exists(TEMP + ".json"):
		DirAccess.remove_absolute(TEMP + ".json")
	get_tree().paused = false


func test_death_continue_restores_lives_and_resets_score() -> void:
	var rc := _human(4)
	var sector := rc.run.sector
	rc.world.lives = 0
	rc.world.score.score = 4800
	rc._on_sector_finished(false)
	assert_eq(rc.state, RunController.State.CONTINUE, "a life-loss opens the continue")
	assert_false(rc.world.running)
	rc._accept_continue()
	assert_eq(rc.state, RunController.State.PLAYING)
	assert_eq(rc.run.sector, sector, "a continue replays the sector")
	assert_eq(rc.world.lives, ContinueRules.CONTINUE_LIVES)
	assert_eq(rc.world.score.score, 1, "the score resets to the continue count")
	assert_true(rc.arcade.continues.disqualifies_leaderboard())
	assert_false(rc.meta.campaign_cleared, "continuing has not won the run")
	assert_true(rc.world.running)
	assert_true(rc.world.controller.can_respawn)


func test_declining_a_continue_ends_the_run() -> void:
	var rc := _human(4)
	watch_signals(EventBus)
	rc.world.lives = 0
	rc._on_sector_finished(false)
	rc._decline_continue()
	assert_eq(rc.state, RunController.State.ENDED)
	assert_signal_emitted(EventBus, "run_ended")
	var ended: Array = get_signal_parameters(EventBus, "run_ended")
	assert_false(bool(ended[0]))
	assert_eq(rc.arcade.continues.continues_used(), 0, "declining spends nothing")


func test_continue_countdown_expiry_ends_the_run() -> void:
	var rc := _human(4)
	rc.world.lives = 0
	rc._on_sector_finished(false)
	rc._process(ContinueRules.COUNTDOWN_S)
	assert_eq(rc.state, RunController.State.ENDED)


func test_autoplay_death_still_ends_immediately() -> void:
	var rc := _started(8, true)
	rc.world.lives = 0
	rc._on_sector_finished(false)
	assert_eq(rc.state, RunController.State.ENDED)
	assert_eq(rc.arcade.continues.continues_used(), 0)


func test_final_boss_escape_is_a_loss_with_no_continue() -> void:
	var rc := _human(6)
	rc.run.sector = RunState.TOTAL_SECTORS - 1
	rc.world.lives = 0
	rc.world.boss_fled = true
	rc.world.score.score = 9000
	watch_signals(EventBus)
	rc._on_sector_finished(true)
	assert_eq(rc.state, RunController.State.ENDED, "a final escape ends the run")
	assert_ne(rc.state, RunController.State.CONTINUE)
	assert_signal_emitted(EventBus, "run_ended")
	var ended: Array = get_signal_parameters(EventBus, "run_ended")
	assert_false(bool(ended[0]), "the final boss must be killed to win")
	var stats: Dictionary = ended[1]
	assert_false(rc.meta.endless_active)
	assert_false(rc.meta.campaign_cleared)
	assert_eq(rc.arcade.continues.continues_used(), 0)
	assert_false(bool(stats.get("unranked", false)))
	assert_eq(int(rc.run.stats.sectors_cleared), 0)


func test_earlier_escape_still_clears_when_lives_are_gone() -> void:
	var rc := _human(6)
	rc.world.lives = 0
	rc.world.boss_fled = true
	rc._on_sector_finished(true)
	assert_eq(rc.state, RunController.State.DRAFT, "an earlier escape still clears")
	assert_ne(rc.state, RunController.State.CONTINUE)
	assert_eq(int(rc.run.stats.sectors_cleared), 1)


func test_score_extend_grants_a_life() -> void:
	var rc := _human(3)
	var before := rc.world.lives
	EventBus.score_changed.emit(ExtendRules.FIRST_AT, ExtendRules.FIRST_AT, 1.0, 0)
	assert_eq(rc.world.lives, before + 1, "10,000 points grants one extend")
	assert_eq(rc.arcade.extend_rules.awarded(), 1)
	EventBus.score_changed.emit(ExtendRules.FIRST_AT + ExtendRules.EVERY_AT,
		ExtendRules.EVERY_AT, 1.0, 0)
	assert_eq(rc.world.lives, before + 2, "the next threshold grants another")
	assert_eq(rc.arcade.extend_rules.next_threshold(), ExtendRules.FIRST_AT + ExtendRules.EVERY_AT * 2)


func test_clean_sector_opens_one_bonus_and_pays_it() -> void:
	var rc := _human(5)
	rc.world.tick_count = 1
	rc._on_sector_finished(true)
	assert_eq(rc.state, RunController.State.BONUS, "a played no-hit sector opens the rush")
	assert_eq(rc.world.pickups.live.size(), RunArcade.BONUS_MEDALS)
	assert_true(rc.world.controller.health.is_invulnerable())
	EventBus.pickup_collected.emit(PickupField.MEDAL_ID, Vector2(400, 300))
	assert_eq(rc.arcade.rush_collected, 1)
	rc._cash_out_bonus()
	assert_eq(rc.state, RunController.State.DRAFT)
	assert_eq(rc.world.score.score, BonusStageRules.PAYOUT_MULT, "one medal pays the rush multiplier")
	assert_true(rc.arcade.bonus.used_this_run())
	assert_false(rc.world.controller.health.is_invulnerable())
	rc.world.tick_count = 2
	rc._on_sector_finished(true)
	assert_eq(rc.state, RunController.State.DRAFT, "the rush is once per run")


func test_synthetic_and_autoplay_clears_skip_the_bonus() -> void:
	var human := _human(5)
	human._on_sector_finished(true)
	assert_eq(human.state, RunController.State.DRAFT, "a clear with no ticks stays on the draft path")
	var bot := _started(5, true)
	bot.world.tick_count = 30
	bot._on_sector_finished(true)
	assert_eq(bot.state, RunController.State.DRAFT, "autoplay does not stop for the rush")


func test_side_objective_rewards_show_on_the_results() -> void:
	var rc := _human(9)
	rc.profile = Profile.load_from(TEMP)
	rc.profile.path = TEMP
	rc.profile.read_only = false
	var expected := 0
	var rows: Array = rc.arcade.objectives.to_dict()["objectives"]
	assert_eq(rows.size(), RunArcade.OBJECTIVE_COUNT)
	for row: Variant in rows:
		if not row is Dictionary:
			continue
		var item := row as Dictionary
		expected += int(item.get("reward", 0))
		_complete_objective(String(item.get("id", "")), int(float(item.get("target", 0.0))))
	watch_signals(EventBus)
	rc._on_sector_finished(false)
	assert_signal_emitted(EventBus, "run_ended")
	var stats: Dictionary = get_signal_parameters(EventBus, "run_ended")[1]
	assert_eq(int(stats.get("objective_reward", 0)), expected)
	assert_gt(int(stats.get("score", 0)), 0)
	var text := String(stats.get("objectives", ""))
	assert_string_contains(text, "+")
	var screen := rc.get_parent().get_node("UI/EndScreen") as EndScreen
	assert_string_contains(screen.stats_label.text, "Side objectives")
	assert_string_contains(screen.stats_label.text, text)


func test_a_continue_keeps_the_score_off_the_board() -> void:
	var main := _main()
	var rc := main.get_node("RunController") as RunController
	rc.autoplay = false
	rc.profile = Profile.load_from(TEMP)
	rc.profile.path = TEMP
	rc.profile.read_only = false
	rc.history_path = TEMP + ".json"
	EventBus.start_requested.emit(12)
	rc.world.set_physics_process(false)
	await get_tree().process_frame
	var shell := main.get_node("UI/MetaShell") as MetaShell
	assert_not_null(shell, "the results screen's shell is up")
	var before := shell.leaderboard.top("normal").size()
	rc.world.lives = 0
	rc.world.score.score = 25000
	rc._on_sector_finished(false)
	rc._accept_continue()
	rc.world.score.score = 25000
	rc.run.score = 25000
	rc.world.lives = 0
	rc._on_sector_finished(false)
	rc._decline_continue()
	var screen := main.get_node("UI/EndScreen") as EndScreen
	assert_string_contains(screen.stats_label.text, "Board  unranked")
	assert_string_contains(screen.stats_label.text, "Continues  1")
	var saved := Profile.load_from(TEMP)
	assert_eq(saved.best("normal"), 0, "the reset run does not raise the profile best")
	assert_eq(shell.leaderboard.top("normal").size(), before, "the board does not take the score")
	assert_eq(shell.last_rank, -1)


func _main() -> Node:
	return add_child_autofree(MAIN.instantiate())


func _started(seed: int, bot: bool) -> RunController:
	var rc := _main().get_node("RunController") as RunController
	rc.autoplay = bot
	rc.profile = Profile.load_from(TEMP)
	rc.profile.path = TEMP
	rc.profile.read_only = true
	EventBus.start_requested.emit(seed)
	rc.world.set_physics_process(false)
	return rc


func _human(seed: int) -> RunController:
	return _started(seed, false)


func _complete_objective(id: String, target: int) -> void:
	match id:
		"kills", "clean":
			for _i in target:
				EventBus.enemy_destroyed.emit(&"dart", Vector2.ZERO, 10)
		"medals":
			for _i in target:
				EventBus.pickup_collected.emit(PickupField.MEDAL_ID, Vector2.ZERO)
		"boss":
			EventBus.boss_defeated.emit("Wyrm", Vector2.ZERO)
