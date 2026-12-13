extends GutTest
## BONUS-1 contract tests: BonusStageRules is a pure, standalone medal-rush
## rules object. Time is always passed in, so nothing here depends on a clock.


func test_bonus_unlocks_on_no_miss_sector() -> void:
	var rules := BonusStageRules.new()
	assert_true(rules.eligible({"hits_taken": 0, "medals": 0, "time_s": 42.0}),
		"a no-hit sector qualifies even with no medals")
	assert_true(rules.eligible({"hits_taken": 3, "medals": BonusStageRules.MEDAL_GOAL, "time_s": 42.0}),
		"a hit sector qualifies once it reaches the medal goal")
	assert_false(rules.eligible({"hits_taken": 3, "medals": BonusStageRules.MEDAL_GOAL - 1, "time_s": 42.0}),
		"one medal short leaves a hit sector ineligible")

	assert_true(rules.start(0.0, 5), "an eligible run can start the bonus")
	assert_false(rules.eligible({"hits_taken": 0, "medals": 0, "time_s": 42.0}),
		"a spent bonus is never offered again this run")


func test_bonus_timer_and_payout() -> void:
	var rules := BonusStageRules.new()
	assert_true(rules.start(100.0, 4), "the rush opens at the passed time")

	assert_false(rules.finished(100.0 + BonusStageRules.DURATION_S - 0.01),
		"the rush is still running just before DURATION_S")
	assert_true(rules.collect(2), "a medal value counts while the rush is open")
	assert_true(rules.collect(3), "further medals count while the rush is open")

	assert_true(rules.finished(100.0 + BonusStageRules.DURATION_S),
		"the rush finishes at DURATION_S")
	assert_true(rules.finished(100.0 + BonusStageRules.DURATION_S + 1.0),
		"finished() stays true after the deadline")
	assert_eq(rules.payout(), 5 * BonusStageRules.PAYOUT_MULT,
		"payout is collected value times the multiplier")
	assert_false(rules.collect(1), "medals do not count once the rush has finished")


func test_bonus_only_once_per_run() -> void:
	var rules := BonusStageRules.new()
	assert_false(rules.used_this_run(), "a fresh run has not used its bonus")
	assert_true(rules.start(0.0, 3), "the first bonus starts")
	assert_true(rules.used_this_run(), "starting marks the bonus as used")
	assert_false(rules.start(1.0, 3), "a second start in the same run is refused")

	rules.reset_run()
	assert_false(rules.used_this_run(), "reset_run clears the once-per-run trigger")
	assert_true(rules.eligible({"hits_taken": 0, "medals": 0, "time_s": 1.0}),
		"the next run can be offered the bonus again")
	assert_true(rules.start(2.0, 3), "the next run can start it again")


func test_perfect_bonus() -> void:
	var perfect := BonusStageRules.new()
	assert_true(perfect.start(0.0, 3), "the perfect run starts")
	for _i in 3:
		assert_true(perfect.collect(1), "every spawned medal is collected")
	assert_eq(perfect.payout(), 3 * BonusStageRules.PAYOUT_MULT + BonusStageRules.PERFECT_BONUS,
		"collecting every spawned medal adds the perfect bonus")

	var skipped := BonusStageRules.new()
	assert_true(skipped.start(0.0, 3), "a second run starts")
	assert_true(skipped.collect(1), "one medal of three is collected")
	assert_true(skipped.collect(1), "two medals of three are collected")
	assert_eq(skipped.payout(), 2 * BonusStageRules.PAYOUT_MULT,
		"a missed medal gives no perfect bonus")
