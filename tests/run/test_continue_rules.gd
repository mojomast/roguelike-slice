extends GutTest
## CONTINUE-1 contract tests: ContinueRules is a pure, standalone arcade
## continue-screen state machine. Time is passed in, so every case is
## deterministic and headless.


func test_continue_restores_lives_and_resets_score() -> void:
	var rules := ContinueRules.new()
	rules.on_game_over(0.0, 543210)
	var result := rules.accept(1.0)
	assert_true(bool(result["ok"]), "accepting inside the countdown continues the run")
	assert_eq(int(result["lives"]), ContinueRules.CONTINUE_LIVES,
		"a continue restores the configured lives")
	assert_eq(int(result["score"]), 1,
		"the score resets to zero with the continue count as its last digit")
	assert_lt(int(result["score"]), 543210,
		"the pre-continue score is not carried over")
	assert_eq(int(result["continues_used"]), 1, "the continue is counted")

	rules.on_game_over(2.0, 999999)
	var second := rules.accept(3.0)
	assert_true(bool(second["ok"]), "a second game over can be continued too")
	assert_eq(int(second["lives"]), ContinueRules.CONTINUE_LIVES,
		"every continue restores the same lives")
	assert_eq(int(second["score"]) % 10, 2,
		"the last digit tracks the second continue")


func test_continues_limited_per_run() -> void:
	var rules := ContinueRules.new()
	for i in ContinueRules.MAX_CONTINUES:
		rules.on_game_over(float(i), 100)
		var result := rules.accept(float(i) + 0.5)
		assert_true(bool(result["ok"]), "continue %d is allowed" % (i + 1))
		assert_eq(int(result["continues_used"]), i + 1,
			"each accepted continue is counted")

	rules.on_game_over(100.0, 100)
	var refused := rules.accept(101.0)
	assert_false(bool(refused["ok"]),
		"continues are refused once MAX_CONTINUES is reached")
	assert_eq(int(refused["continues_used"]), ContinueRules.MAX_CONTINUES,
		"the used count stays at the cap")
	assert_eq(rules.continues_used(), ContinueRules.MAX_CONTINUES,
		"the accessor agrees with the refused result")

	rules.reset_run()
	rules.on_game_over(200.0, 100)
	var fresh := rules.accept(201.0)
	assert_true(bool(fresh["ok"]),
		"reset_run restores the continue allowance for a new run")
	assert_eq(int(fresh["continues_used"]), 1,
		"a new run counts continues from zero again")


func test_countdown_expires() -> void:
	var rules := ContinueRules.new()
	assert_eq(rules.seconds_left(0.0), 0, "there is no countdown before a game over")
	assert_false(rules.expired(0.0), "nothing has expired before a game over")

	rules.on_game_over(100.0, 50)
	assert_eq(rules.seconds_left(100.0), int(ContinueRules.COUNTDOWN_S),
		"the countdown starts at COUNTDOWN_S")
	assert_false(rules.expired(100.0), "a fresh game over is not expired")
	var mid := rules.seconds_left(100.0 + ContinueRules.COUNTDOWN_S * 0.5)
	assert_eq(mid, ceili(ContinueRules.COUNTDOWN_S * 0.5),
		"the countdown ticks down as time advances")
	assert_false(rules.expired(100.0 + ContinueRules.COUNTDOWN_S - 0.001),
		"the offer stays live until the final instant")
	assert_true(rules.expired(100.0 + ContinueRules.COUNTDOWN_S),
		"the offer expires exactly at COUNTDOWN_S")
	assert_eq(rules.seconds_left(100.0 + ContinueRules.COUNTDOWN_S), 0,
		"no time is left after expiry")

	var result := rules.accept(100.0 + ContinueRules.COUNTDOWN_S)
	assert_false(bool(result["ok"]), "accepting after expiry fails")
	assert_eq(int(result["continues_used"]), 0,
		"an expired continue is never counted")


func test_continue_marks_run_unranked() -> void:
	var rules := ContinueRules.new()
	assert_false(rules.disqualifies_leaderboard(), "a fresh run is ranked")

	rules.on_game_over(0.0, 100)
	assert_false(rules.disqualifies_leaderboard(),
		"a game over on its own does not disqualify the run")

	var result := rules.accept(0.5)
	assert_true(bool(result["ok"]), "the continue is accepted")
	assert_true(rules.disqualifies_leaderboard(),
		"using any continue disqualifies the leaderboard")

	rules.reset_run()
	assert_false(rules.disqualifies_leaderboard(),
		"reset_run restores ranking for a new run")
