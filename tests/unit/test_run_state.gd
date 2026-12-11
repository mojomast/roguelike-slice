extends GutTest


func test_targets_escalate() -> void:
	var run := RunState.new(1)
	for i in RunState.TOTAL_ROUNDS - 1:
		assert_lt(run.target_for(i), run.target_for(i + 1))
	assert_gt(run.target_for(RunState.TOTAL_ROUNDS), run.target_for(RunState.TOTAL_ROUNDS - 1))


func test_difficulty_escalates() -> void:
	var run := RunState.new(1)
	assert_lt(run.ticks_per_second_for(0), run.ticks_per_second_for(4))
	assert_lt(run.enemy_count_for(0), run.enemy_count_for(4))


func test_final_round_detection() -> void:
	var run := RunState.new(1)
	assert_false(run.is_final_round())
	for i in RunState.TOTAL_ROUNDS - 1:
		run.advance()
	assert_true(run.is_final_round())


func test_modifiers_flow_into_round_rules() -> void:
	var run := RunState.new(3)
	var reg := ModifierRegistry.load_dir()
	run.add_modifier(reg.get_def(&"wraparound"))
	var sim := run.build_round()
	assert_true(sim.rules.b("wrap_edges"))


func test_time_dilation_extends_round() -> void:
	var run := RunState.new(3)
	var base := run.time_limit_for(0, run.rules())
	run.add_modifier(ModifierRegistry.load_dir().get_def(&"time_dilation"))
	assert_almost_eq(run.time_limit_for(0, run.rules()), base + 6.0, 0.001)


func test_same_seed_same_offers() -> void:
	var reg := ModifierRegistry.load_dir()
	var a := RunState.new(77).roll_offer(reg)
	var b := RunState.new(77).roll_offer(reg)
	assert_eq(a, b)


func test_record_round_accumulates_stats() -> void:
	var run := RunState.new(1)
	var sim := run.build_round()
	sim.score = 50
	sim.foods_eaten = 4
	sim.max_combo = 2
	run.record_round(sim, true)
	assert_eq(run.total_score, 50)
	assert_eq(run.stats.foods, 4)
	assert_eq(run.stats.max_combo, 2)
	assert_eq(run.stats.rounds_cleared, 1)


func test_build_round_matches_round_index() -> void:
	var run := RunState.new(5)
	run.advance()
	run.advance()
	var sim := run.build_round()
	assert_eq(sim.round_index, 2)
	assert_eq(sim.enemies.size(), run.enemy_count_for(2))
