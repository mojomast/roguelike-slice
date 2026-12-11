extends GutTest
## Drives the real main scene through a run: title -> rounds -> shop -> end.

var main: RunController


func before_each() -> void:
	main = load("res://src/core/main.tscn").instantiate()
	add_child_autofree(main)
	watch_signals(EventBus)


func after_each() -> void:
	get_tree().paused = false
	Engine.time_scale = 1.0


func test_starts_on_title() -> void:
	assert_eq(main.state, RunController.State.TITLE)


func test_start_run_builds_first_round() -> void:
	EventBus.start_requested.emit(123)
	assert_eq(main.state, RunController.State.INTRO)
	assert_eq(main.run.run_seed, 123)
	assert_eq(main.run.round_index, 0)
	assert_signal_emitted(EventBus, "round_started")
	assert_signal_emitted(EventBus, "sim_created")


func test_intro_then_playing_steps_sim() -> void:
	main.start_run(7)
	main._process(RunController.INTRO_TIME + 0.01)
	assert_eq(main.state, RunController.State.PLAYING)
	main._process(0.5)
	assert_gt(main.sim.tick_count, 0)
	assert_signal_emitted(EventBus, "sim_stepped")


func test_clearing_offers_upgrades_and_pick_advances() -> void:
	main.start_run(7)
	main._process(RunController.INTRO_TIME + 0.01)
	main.sim.score = 99999
	main._process(0.001)
	assert_eq(main.state, RunController.State.CLEARED)
	main._process(RunController.CLEAR_DELAY + 0.01)
	assert_eq(main.state, RunController.State.SHOP)
	assert_signal_emitted(EventBus, "upgrades_offered")
	var offer: Array = get_signal_parameters(EventBus, "upgrades_offered")[0]
	assert_eq(offer.size(), 3)
	EventBus.upgrade_chosen.emit(offer[1].id)
	assert_eq(main.run.round_index, 1)
	assert_eq(main.run.modifier_ids, [offer[1].id] as Array[StringName])
	assert_eq(main.state, RunController.State.INTRO)


func test_upgrade_outside_shop_is_ignored() -> void:
	main.start_run(7)
	EventBus.upgrade_chosen.emit(&"wraparound")
	assert_eq(main.run.modifier_ids.size(), 0)


func test_death_ends_run_as_loss() -> void:
	main.start_run(7)
	main._process(RunController.INTRO_TIME + 0.01)
	main.sim.alive = false
	main.sim.death_reason = "wall"
	main._process(0.001)
	assert_eq(main.state, RunController.State.DYING)
	main._process(RunController.DYING_TIME + 0.01)
	assert_eq(main.state, RunController.State.ENDED)
	assert_signal_emitted_with_parameters(EventBus, "round_failed", [0, main.sim.score, 60, "wall"])
	var params: Array = get_signal_parameters(EventBus, "run_ended")
	assert_false(params[0])
	assert_eq(params[1].reason, "wall")


func test_timeout_fails_round() -> void:
	main.start_run(7)
	main._process(RunController.INTRO_TIME + 0.01)
	main.sim.alive = true
	main._time_left = 0.0001
	main._accum = -1000.0
	main._process(0.01)
	assert_eq(main.state, RunController.State.DYING)
	assert_eq(get_signal_parameters(EventBus, "round_failed")[3], "time")


func test_clearing_final_round_wins() -> void:
	main.start_run(7)
	for i in RunState.TOTAL_ROUNDS - 1:
		main.run.advance()
	main._start_round()
	main._process(RunController.INTRO_TIME + 0.01)
	main.sim.score = 99999
	main._process(0.001)
	main._process(RunController.CLEAR_DELAY + 0.01)
	assert_eq(main.state, RunController.State.ENDED)
	assert_true(get_signal_parameters(EventBus, "run_ended")[0])


func test_restart_request_starts_new_run() -> void:
	main.start_run(7)
	EventBus.restart_requested.emit()
	assert_eq(main.state, RunController.State.INTRO)
	assert_eq(main.run.round_index, 0)
