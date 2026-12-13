extends GutTest
## Weekly Challenge contract: the roster is complete, dates inside one ISO week
## share a challenge, a week boundary rotates it, goal evaluation is sane, and
## every referenced modifier .tres exists.

const MODIFIERS_DIR := "res://data/modifiers"


func test_same_date_same_challenge() -> void:
	var a := ChallengeLibrary.for_date(20261209)
	var b := ChallengeLibrary.for_date(20261209)
	assert_not_null(a)
	assert_not_null(b)
	assert_eq(a.id, b.id, "the same date always yields the same challenge")
	assert_eq(a.title, b.title)
	# Monday 2026-12-07 through Sunday 2026-12-13 are one ISO week.
	assert_eq(ChallengeLibrary.for_date(20261207).id, a.id, "Monday shares the week")
	assert_eq(ChallengeLibrary.for_date(20261213).id, a.id, "Sunday shares the week")
	# And every roster entry is reachable and valid.
	var ids := {}
	for def in ChallengeLibrary.all():
		assert_true(def.is_valid_goal(), "%s has a known goal kind" % def.id)
		ids[def.id] = true
	assert_between(ids.size(), 8, 12, "roster is 8-12 challenges")
	var seen := {}
	for day in range(1, 15):
		var def := ChallengeLibrary.for_date(20261200 + day)
		assert_not_null(def)
		seen[def.id] = true
	assert_gt(seen.size(), 1, "the challenge varies over time")


func test_week_boundary_changes_challenge() -> void:
	# Sunday 2026-12-13 ends ISO week 50; Monday 2026-12-14 starts week 51.
	var sunday := ChallengeLibrary.for_date(20261213)
	var monday := ChallengeLibrary.for_date(20261214)
	assert_not_null(sunday)
	assert_not_null(monday)
	assert_ne(sunday.id, monday.id, "crossing an ISO week boundary changes the challenge")
	# A week is stable across all seven of its days.
	for day in range(7, 14):
		assert_eq(ChallengeLibrary.for_date(20261200 + day).id, sunday.id, "202612%02d is in week 50" % day)


func test_goal_evaluation() -> void:
	var reach := _goal_def(ChallengeDef.GOAL_REACH_SECTOR, 3)
	var reach_partial := ChallengeLibrary.evaluate(reach, {"reached_sector": 2})
	assert_false(bool(reach_partial["done"]))
	assert_almost_eq(float(reach_partial["progress"]), 2.0 / 3.0, 0.0001)
	var reach_done := ChallengeLibrary.evaluate(reach, {"sector": 3})
	assert_true(bool(reach_done["done"]), "fallback sector key works")
	assert_almost_eq(float(reach_done["progress"]), 1.0, 0.0001)

	var flawless := _goal_def(ChallengeDef.GOAL_NO_LIVES_LOST, 0)
	var clean := ChallengeLibrary.evaluate(flawless, {"lives_lost": 0})
	assert_true(bool(clean["done"]))
	assert_almost_eq(float(clean["progress"]), 1.0, 0.0001)
	var hurt := ChallengeLibrary.evaluate(flawless, {"deaths": 1})
	assert_false(bool(hurt["done"]), "deaths is used as a fallback")
	assert_almost_eq(float(hurt["progress"]), 0.5, 0.0001)

	var score := _goal_def(ChallengeDef.GOAL_SCORE_AT_LEAST, 1000)
	var low := ChallengeLibrary.evaluate(score, {"score": 500})
	assert_false(bool(low["done"]))
	assert_almost_eq(float(low["progress"]), 0.5, 0.0001)
	var high := ChallengeLibrary.evaluate(score, {"score": 1500})
	assert_true(bool(high["done"]))
	assert_almost_eq(float(high["progress"]), 1.0, 0.0001)

	var no_option := _goal_def(ChallengeDef.GOAL_WIN_WITHOUT_OPTION, 0)
	var perfect := ChallengeLibrary.evaluate(no_option, {"won": true, "options": 0})
	assert_true(bool(perfect["done"]))
	assert_almost_eq(float(perfect["progress"]), 1.0, 0.0001)
	var with_option := ChallengeLibrary.evaluate(no_option, {"won": true, "options": 1})
	assert_false(bool(with_option["done"]))
	assert_gt(float(with_option["progress"]), 0.0)
	assert_lt(float(with_option["progress"]), 1.0)
	var lost := ChallengeLibrary.evaluate(no_option, {"won": false})
	assert_false(bool(lost["done"]))
	assert_almost_eq(float(lost["progress"]), 0.0, 0.0001)

	var unknown := _goal_def("not_a_goal", 1)
	var missing := ChallengeLibrary.evaluate(unknown, {})
	assert_false(bool(missing["done"]))
	assert_almost_eq(float(missing["progress"]), 0.0, 0.0001)


func test_modifier_ids_exist() -> void:
	var index := ResourceDirectory.index_by_id(MODIFIERS_DIR)
	assert_gt(index.size(), 0, "modifier data exists")
	var seen := {}
	for def in ChallengeLibrary.all():
		assert_false(seen.has(def.id), "challenge id %s is unique" % def.id)
		seen[def.id] = true
		assert_between(def.pressure, 0, RunOptions.MAX_PRESSURE)
		assert_ne(def.title, "")
		assert_ne(def.reward_text, "")
		assert_false(def.modifier_ids.is_empty(), "%s names at least one modifier" % def.id)
		for id: String in def.modifier_ids:
			assert_true(index.has(StringName(id)), "%s references missing modifier %s" % [def.id, id])
			var res: Resource = load("%s/%s.tres" % [MODIFIERS_DIR, id])
			assert_not_null(res, "modifier %s .tres loads" % id)
			assert_eq(String(res.get("id")), id)


func _goal_def(kind: String, value: int) -> ChallengeDef:
	var def := ChallengeDef.new()
	def.id = &"test_goal"
	def.goal = {"kind": kind, "value": value}
	return def
