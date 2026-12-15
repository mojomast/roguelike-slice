extends GutTest
## EVO-TYP-1 contract: pure typing combat rules (word picking, outcomes, typo grace).


func _bank(words: Array[String]) -> WordBankDef:
	var bank := WordBankDef.new()
	bank.id = &"test_words"
	bank.theme = "Test"
	var packed := PackedStringArray()
	for word in words:
		packed.append(word)
	bank.words = packed
	return bank


func test_word_pick_avoids_shared_opening_letters() -> void:
	var bank := _bank([
		"alpha", "anchor", "arrow", "bravo", "bloom",
		"cobalt", "crisp", "delta", "dusk", "ember",
	])
	var picked := TypingCombatRules.pick_words(bank, 5, SeededRng.new(7))
	assert_eq(picked.size(), 5, "picks the requested number of words")
	var letters: Dictionary = {}
	for word in picked:
		var letter := word.substr(0, 1)
		assert_false(letters.has(letter), "opening letters are unique: %s" % word)
		letters[letter] = true
	var again := TypingCombatRules.pick_words(bank, 5, SeededRng.new(7))
	assert_eq(again, picked, "word picking is deterministic for a seed")
	var other := TypingCombatRules.pick_words(bank, 5, SeededRng.new(99))
	assert_ne(other, picked, "a different seed chooses a different order")
	var small := _bank(["alpha", "anchor", "arrow"])
	var filled := TypingCombatRules.pick_words(small, 2, SeededRng.new(3))
	assert_eq(filled.size(), 2, "falls back to unused words when letters run out")
	assert_ne(filled[0], filled[1], "fallback does not repeat a word")


func test_reflect_charge_chain_and_recovery_outcomes() -> void:
	var reflect := TypingCombatRules.outcome(TypingCombatRules.Kind.REFLECT, 1.0, 0.0, null)
	assert_true(bool(reflect["redirects_attached_energy"]), "reflect redirects attached energy")
	assert_gte(int(reflect["redirects"]), 1, "reflect redirects at least one projectile")

	var charge_low := TypingCombatRules.outcome(TypingCombatRules.Kind.CHARGE, 1.0, 0.1, null)
	var charge_one := TypingCombatRules.outcome(TypingCombatRules.Kind.CHARGE, 1.0, 0.3, null)
	var charge_two := TypingCombatRules.outcome(TypingCombatRules.Kind.CHARGE, 1.0, 0.8, null)
	var charge_three := TypingCombatRules.outcome(TypingCombatRules.Kind.CHARGE, 1.0, 1.5, null)
	assert_eq(int(charge_low["charge_stage"]), 0, "early release is stage 0")
	assert_eq(int(charge_one["charge_stage"]), 1, "0.3 s reaches stage 1")
	assert_eq(int(charge_two["charge_stage"]), 2, "0.8 s reaches stage 2")
	assert_eq(int(charge_three["charge_stage"]), 3, "1.5 s reaches stage 3")

	var chain_full := TypingCombatRules.outcome(TypingCombatRules.Kind.CHAIN, 1.0, 0.0, null)
	var chain_bounded := TypingCombatRules.outcome(
		TypingCombatRules.Kind.CHAIN, 1.0, 0.0, null, {"chain_length": 12}
	)
	var chain_low := TypingCombatRules.outcome(TypingCombatRules.Kind.CHAIN, 0.1, 0.0, null)
	assert_eq(int(chain_full["chain_depth"]), TypingCombatRules.MAX_CHAIN_DEPTH, "chain reaches max depth")
	assert_eq(int(chain_bounded["chain_depth"]), 4, "chain depth is bounded to 4")
	assert_eq(int(chain_low["chain_depth"]), 1, "low accuracy links only one word")

	var recovery := TypingCombatRules.outcome(TypingCombatRules.Kind.RECOVERY, 0.5, 0.0, null)
	assert_true(bool(recovery["accessible"]), "recovery is marked accessible")
	assert_lte(
		int(recovery["max_word_length"]),
		TypingCombatRules.RECOVERY_MAX_WORD_LENGTH,
		"recovery uses short words"
	)

	var priority := TypingCombatRules.outcome(TypingCombatRules.Kind.PRIORITY, 0.95, 0.0, null)
	assert_true(bool(priority["priority"]), "high accuracy wins priority")
	var weakpoint := TypingCombatRules.outcome(TypingCombatRules.Kind.WEAKPOINT, 1.0, 0.0, null)
	assert_gt(float(weakpoint["weakpoint_mult"]), 1.0, "weakpoint improves damage")
	var branch := TypingCombatRules.outcome(
		TypingCombatRules.Kind.BRANCH, 1.0, 0.0, null, {"route_option": &"neon_fork"}
	)
	assert_eq(branch["route_option"], &"neon_fork", "branch command selects route option id")

	var plain := TypingCombatRules.outcome(
		TypingCombatRules.Kind.WEAKPOINT, 1.0, 0.0, {"element": "kinetic"}
	)
	var solar := TypingCombatRules.outcome(
		TypingCombatRules.Kind.WEAKPOINT, 1.0, 0.0, {"element": "solar", "archetype": "mirror_engine"}
	)
	assert_gt(float(solar["damage_mult"]), float(plain["damage_mult"]), "build table modifies outcome")
	var solar_charge := TypingCombatRules.outcome(
		TypingCombatRules.Kind.CHARGE, 1.0, 0.3, {"element": "solar"}
	)
	assert_eq(int(solar_charge["charge_stage"]), 2, "solar charge affinity adds a stage")


func test_single_typo_grace_is_configurable() -> void:
	assert_eq(TypingCombatRules.DEFAULT_GRACE_TYPOS, 1, "grace defaults to one typo")
	assert_eq(TypingCombatRules.mistakes_after_grace(1), 0, "one typo is forgiven by default")
	assert_eq(TypingCombatRules.mistakes_after_grace(2), 1, "the second typo counts")
	assert_true(TypingCombatRules.typo_forgiven(1), "the single typo is covered")
	assert_false(TypingCombatRules.typo_forgiven(2), "the second typo is not covered")

	assert_eq(TypingCombatRules.mistakes_after_grace(1, 0), 1, "grace 0 penalises one typo")
	assert_eq(TypingCombatRules.mistakes_after_grace(2, 2), 0, "grace 2 forgives two typos")
	assert_true(TypingCombatRules.typo_forgiven(2, 2), "grace 2 covers the second typo")

	var default_payload := TypingCombatRules.outcome(
		TypingCombatRules.Kind.REFLECT, 1.0, 0.0, null, {"mistakes": 1}
	)
	assert_eq(int(default_payload["grace_typos"]), 1, "default payload grace is 1")
	assert_eq(int(default_payload["mistakes_forgiven"]), 1, "default payload forgives one")
	assert_eq(int(default_payload["penalized_mistakes"]), 0, "default leaves no penalty")
	var strict_payload := TypingCombatRules.outcome(
		TypingCombatRules.Kind.REFLECT, 1.0, 0.0, null, {"grace_typos": 0, "mistakes": 1}
	)
	assert_eq(int(strict_payload["grace_typos"]), 0, "grace is configurable to 0")
	assert_eq(int(strict_payload["penalized_mistakes"]), 1, "strict mode penalises the typo")
