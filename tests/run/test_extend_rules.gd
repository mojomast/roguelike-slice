extends GutTest
## EXTEND-1 contract tests: ExtendRules is a pure, standalone score-based extra
## life ladder. No scene tree, no signals and no RNG are involved.

const FIRST := 10000
const EVERY := 30000


func test_score_extends_at_thresholds() -> void:
	var rules := ExtendRules.new()
	rules.configure(FIRST, EVERY, 4, 9)

	assert_eq(rules.next_threshold(), FIRST, "the first extend sits at FIRST_AT")
	assert_eq(rules.on_score(FIRST - 1, 1), 0, "just below the first threshold awards nothing")
	assert_eq(rules.awarded(), 0, "nothing is awarded below the first threshold")
	assert_eq(rules.next_threshold(), FIRST, "the pending threshold does not move")

	assert_eq(rules.on_score(FIRST, 1), 1, "the first threshold awards one life")
	assert_eq(rules.awarded(), 1, "awarded() counts the granted life")
	assert_eq(rules.next_threshold(), FIRST + EVERY, "the next threshold follows EVERY_AT")

	assert_eq(rules.on_score(FIRST + EVERY - 1, 2), 0,
		"just below the second threshold awards nothing")
	assert_eq(rules.on_score(FIRST + EVERY, 2), 1, "the second threshold awards one life")
	assert_eq(rules.next_threshold(), FIRST + 2 * EVERY, "the ladder keeps stepping by EVERY_AT")

	assert_eq(rules.on_score(FIRST + 2 * EVERY, 3), 1, "the third threshold awards one life")
	assert_eq(rules.awarded(), 3, "three thresholds grant three lives")
	assert_eq(rules.next_threshold(), FIRST + 3 * EVERY, "the next threshold is the fourth step")

	var restored := ExtendRules.new()
	restored.from_dict(rules.to_dict())
	assert_eq(restored.awarded(), 3, "a snapshot restores the awarded count")
	assert_eq(restored.next_threshold(), FIRST + 3 * EVERY,
		"a snapshot restores the pending threshold")
	assert_eq(restored.on_score(FIRST + 3 * EVERY, 3), 1,
		"a restored tracker continues the same ladder")


func test_extends_capped_per_run() -> void:
	var rules := ExtendRules.new()
	rules.configure(1000, 1000, 2, 99)

	assert_eq(rules.on_score(100000, 0), 2,
		"a huge jump grants only the MAX_EXTENDS allowance")
	assert_eq(rules.awarded(), 2, "awarded() stops at MAX_EXTENDS")
	assert_eq(rules.next_threshold(), -1, "an exhausted ladder reports no next threshold")
	assert_eq(rules.on_score(200000, 0), 0, "further score cannot exceed MAX_EXTENDS")
	assert_eq(rules.awarded(), 2, "the cap holds across later calls")

	rules.reset_run()
	assert_eq(rules.awarded(), 0, "reset_run() clears the awarded count")
	assert_eq(rules.next_threshold(), 1000, "reset_run() rewinds the ladder")
	assert_eq(rules.on_score(2000, 0), 2, "a fresh run can award its extends again")


func test_lives_never_exceed_max() -> void:
	var rules := ExtendRules.new()
	rules.configure(1000, 1000, 10, 5)

	assert_eq(rules.on_score(5000, 4), 1,
		"five crossed thresholds still only top the stock up to max_lives")
	assert_eq(rules.awarded(), 1, "only the granted life is counted")
	assert_eq(rules.on_score(9000, 5), 0,
		"thresholds crossed at max_lives award nothing")
	assert_eq(rules.on_score(10000, 2), 1,
		"the next threshold awards again once there is room")
	assert_eq(rules.awarded(), 2, "awarded() follows the lives actually granted")
	assert_eq(rules.on_score(50000, 0), 5,
		"a large jump never takes lives past max_lives")
	assert_eq(rules.awarded(), 7, "granted lives accumulate across the run")
	assert_eq(rules.on_score(60000, 5), 0,
		"a full stock at max_lives still receives nothing")


func test_multiple_thresholds_in_one_jump() -> void:
	var rules := ExtendRules.new()
	rules.configure(1000, 1000, 8, 99)

	assert_eq(rules.on_score(3000, 2), 3,
		"one score jump crossing three thresholds awards three lives")
	assert_eq(rules.awarded(), 3, "every crossed threshold counts")
	assert_eq(rules.next_threshold(), 4000, "the ladder lands on the next uncrossed threshold")

	assert_eq(rules.on_score(6000, 5), 3,
		"a second multi-threshold jump awards each life in turn")
	assert_eq(rules.awarded(), 6, "awards from separate jumps stack")
	assert_eq(rules.next_threshold(), 7000, "the pending threshold stays exact")
