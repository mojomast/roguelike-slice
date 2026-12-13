extends GutTest
## AchievementRules: threshold and compound unlocks, progress fractions,
## persistence round-trip and invalid-rule reporting. Pure data in, no scene.

const EPS := 0.0001


func test_threshold_rules_unlock_once() -> void:
	var rules := AchievementRules.new()
	rules.define([
		{"id": "first_blood", "stat": "kills", "op": ">=", "value": 1},
		{"id": "century", "stat": "score", "op": ">=", "value": 1000},
		{"id": "exact_three", "stat": "runs", "op": "==", "value": 3},
	])
	assert_eq(rules.evaluate({"kills": 1, "score": 10, "runs": 0}), ["first_blood"])
	assert_eq(rules.evaluate({"kills": 5, "score": 1000, "runs": 3}),
			["century", "exact_three"])
	assert_eq(rules.evaluate({"kills": 9, "score": 99999, "runs": 3}), [],
			"each id unlocks at most once")
	assert_eq(rules.unlocked(), ["first_blood", "century", "exact_three"])


func test_compound_rules_need_all_parts() -> void:
	var rules := AchievementRules.new()
	rules.define([
		{
			"id": "flawless_pressure",
			"all_of": [
				{"stat": "won", "op": "==", "value": true},
				{"stat": "deaths", "op": "==", "value": 0},
				{"stat": "pressure", "op": ">=", "value": 3},
			],
		},
	])
	assert_eq(rules.evaluate({"won": true, "deaths": 0, "pressure": 2}), [],
			"one unmet part keeps the rule locked")
	assert_eq(rules.evaluate({"won": true, "deaths": 1, "pressure": 5}), [])
	assert_eq(rules.evaluate({"won": true, "deaths": 0, "pressure": 3}),
			["flawless_pressure"])
	assert_eq(rules.evaluate({"won": true, "deaths": 0, "pressure": 9}), [],
			"compound unlocks once")


func test_progress_fraction_and_persistence() -> void:
	var rules := AchievementRules.new()
	rules.define([
		{"id": "kills_100", "stat": "kills", "op": ">=", "value": 100},
		{
			"id": "mixed",
			"all_of": [
				{"stat": "kills", "op": ">=", "value": 100},
				{"stat": "bosses", "op": ">=", "value": 4},
			],
		},
	])
	assert_almost_eq(rules.progress("kills_100", {"kills": 25}), 0.25, EPS)
	assert_almost_eq(rules.progress("mixed", {"kills": 50, "bosses": 4}), 0.5, EPS,
			"compound progress is the minimum over its parts")
	assert_almost_eq(rules.progress("missing", {"kills": 50}), 0.0, EPS)
	rules.evaluate({"kills": 120, "bosses": 4})
	assert_eq(rules.unlocked(), ["kills_100", "mixed"])
	var restored := AchievementRules.new()
	restored.from_dict(rules.to_dict())
	assert_eq(restored.unlocked(), ["kills_100", "mixed"],
			"unlock state survives a round trip")
	assert_almost_eq(restored.progress("kills_100", {"kills": 50}), 0.5, EPS,
			"rules survive a round trip")
	assert_eq(restored.evaluate({"kills": 500, "bosses": 9}), [],
			"restored unlocks are never re-awarded")


func test_invalid_rules_are_reported() -> void:
	var rules := AchievementRules.new()
	rules.define([
		{"id": "good", "stat": "kills", "op": ">=", "value": 2},
		{"id": "bad_op", "stat": "kills", "op": ">", "value": 2},
		{"id": "no_stat", "op": ">=", "value": 2},
		"not a rule",
	])
	assert_eq(rules.invalid_rules().size(), 3)
	assert_eq(rules.evaluate({"kills": 10}), ["good"],
			"invalid rules never unlock")
	assert_eq(rules.unlocked(), ["good"])
