extends GutTest


func test_chain_multiplier_grows_and_caps() -> void:
	var s := ScoreKeeper.new()
	var rules := RuleSet.new()
	assert_eq(s.add_kill(100, rules), 120, "first kill already counts as a chain of 1")
	for i in 100:
		s.add_kill(100, rules)
	assert_almost_eq(s.multiplier(), ScoreKeeper.CHAIN_CAP, 0.001)


func test_chain_breaks_after_window() -> void:
	var s := ScoreKeeper.new()
	var rules := RuleSet.new()
	s.add_kill(100, rules)
	s.add_kill(100, rules)
	s.tick(rules.f("chain_window") + 0.1)
	assert_almost_eq(s.multiplier(), 1.0, 0.001)


func test_score_mult_rule() -> void:
	var s := ScoreKeeper.new()
	var rules := RuleSet.new()
	var u := UpgradeDef.new()
	u.effects = {"score_mult": 2.0}
	rules.apply(u)
	assert_eq(s.add_kill(100, rules), 240)
