extends GutTest
## TST-25 coverage tests: pure, headless-safe behaviour of the typing data
## models, the autopilot and the word carrier. These assert current behaviour
## only; no production script, scene or resource is touched.

func test_coverage_file_loads_and_runs() -> void:
	assert_true(true, "the coverage test file loads and runs")


func _carrier() -> TypingCarrier:
	return autofree(TypingCarrier.new()) as TypingCarrier


func test_typing_difficulty_def_defaults() -> void:
	var def := TypingDifficultyDef.new()
	assert_eq(def.id, &"", "id starts empty")
	assert_eq(def.display_name, "", "display name starts empty")
	assert_false(def.any_key_counts, "no difficulty starts on any-key mode")
	assert_eq(def.min_word_len, 3, "shortest word band defaults to 3")
	assert_eq(def.max_word_len, 8, "longest word band defaults to 8")
	assert_eq(def.phrase_min_words, 2, "shortest phrase defaults to 2 words")
	assert_eq(def.phrase_max_words, 4, "longest phrase defaults to 4 words")
	assert_false(def.case_sensitive, "matching defaults to case-insensitive")
	assert_false(def.require_punctuation, "punctuation starts optional")
	assert_almost_eq(def.approach_speed_mult, 1.0, 0.0001, "approach speed is neutral")
	assert_almost_eq(def.glyph_shot_rate_mult, 1.0, 0.0001, "glyph rate is neutral")
	assert_eq(def.mistake_rule, TypingDifficultyDef.MistakeRule.NONE,
		"mistakes are ignored by default")
	assert_eq(def.mistakes_before_step, 3, "STEP_AFTER_N defaults to three mistakes")
	assert_false(def.mistake_resets_word, "a mistake keeps the word by default")
	assert_eq(def.combo_tiers, PackedInt32Array([5, 10, 20, 35, 50]),
		"combo tiers default to the five shipped starts")
	assert_almost_eq(def.target_wpm, 20.0, 0.0001, "target wpm defaults to 20")


func test_typing_difficulty_def_mistake_rule_order() -> void:
	assert_eq(TypingDifficultyDef.MistakeRule.NONE, 0, "NONE is the neutral rule")
	assert_eq(TypingDifficultyDef.MistakeRule.STEP_AFTER_N, 1, "STEP_AFTER_N follows NONE")
	assert_eq(TypingDifficultyDef.MistakeRule.STEP, 2, "STEP follows STEP_AFTER_N")
	assert_eq(TypingDifficultyDef.MistakeRule.RESET, 3, "RESET is the harshest rule")
	assert_eq(TypingDifficultyDef.MistakeRule.values().size(), 4, "exactly four rules ship")


func test_typing_difficulty_def_values_duplicate() -> void:
	var def := TypingDifficultyDef.new()
	def.id = &"coverage"
	def.display_name = "Coverage"
	def.case_sensitive = true
	def.mistake_rule = TypingDifficultyDef.MistakeRule.RESET
	def.combo_tiers = PackedInt32Array([1, 2])
	def.target_wpm = 42.5
	var copy := def.duplicate(true) as TypingDifficultyDef
	assert_not_null(copy, "a difficulty resource duplicates")
	if copy == null:
		return
	assert_eq(copy.id, &"coverage", "the id round-trips")
	assert_eq(copy.display_name, "Coverage", "the display name round-trips")
	assert_true(copy.case_sensitive, "case sensitivity round-trips")
	assert_eq(copy.mistake_rule, TypingDifficultyDef.MistakeRule.RESET,
		"the mistake rule round-trips")
	assert_eq(copy.combo_tiers, PackedInt32Array([1, 2]), "the tier starts round-trip")
	assert_almost_eq(copy.target_wpm, 42.5, 0.0001, "target wpm round-trips")


func test_typing_phase_def_defaults() -> void:
	var phase := TypingPhaseDef.new()
	assert_eq(phase.mechanic, TypingPhaseDef.Mechanic.NONE, "mechanic starts NONE")
	assert_eq(phase.phrases, PackedStringArray(), "no phrases start authored")
	assert_almost_eq(phase.damage_per_word, 0.1, 0.0001, "damage per word defaults to 10%")
	assert_almost_eq(phase.phrase_time, 20.0, 0.0001, "phrase time defaults to 20 seconds")
	assert_null(phase.fail_pattern, "no fail pattern starts authored")
	assert_eq(phase.words_per_phase, 3, "three words clear a phase by default")


func test_typing_phase_def_mechanic_order() -> void:
	assert_eq(TypingPhaseDef.Mechanic.NONE, 0, "NONE is first")
	assert_eq(TypingPhaseDef.Mechanic.PASSCODE, 1, "PASSCODE follows NONE")
	assert_eq(TypingPhaseDef.Mechanic.OVERRIDE_RING, 2, "OVERRIDE_RING is third")
	assert_eq(TypingPhaseDef.Mechanic.CIPHER, 3, "CIPHER is fourth")
	assert_eq(TypingPhaseDef.Mechanic.BROADSIDE, 4, "BROADSIDE is fifth")
	assert_eq(TypingPhaseDef.Mechanic.CLOT_BURST, 5, "CLOT_BURST is sixth")
	assert_eq(TypingPhaseDef.Mechanic.HEARTBEAT, 6, "HEARTBEAT is seventh")
	assert_eq(TypingPhaseDef.Mechanic.WIND_DOWN, 7, "WIND_DOWN is eighth")
	assert_eq(TypingPhaseDef.Mechanic.REDACTION, 8, "REDACTION is ninth")
	assert_eq(TypingPhaseDef.Mechanic.PISTON, 9, "PISTON is tenth")
	assert_eq(TypingPhaseDef.Mechanic.CORE_CIPHER, 10, "CORE_CIPHER is last")
	assert_eq(TypingPhaseDef.Mechanic.values().size(), 11, "eleven mechanics ship")


func test_typing_phase_def_values_duplicate() -> void:
	var phase := TypingPhaseDef.new()
	phase.mechanic = TypingPhaseDef.Mechanic.CIPHER
	phase.phrases = PackedStringArray(["hold the line", "two words"])
	phase.damage_per_word = 0.25
	phase.phrase_time = 9.5
	phase.words_per_phase = 5
	var copy := phase.duplicate(true) as TypingPhaseDef
	assert_not_null(copy, "a phase resource duplicates")
	if copy == null:
		return
	assert_eq(copy.mechanic, TypingPhaseDef.Mechanic.CIPHER, "the mechanic round-trips")
	assert_eq(copy.phrases, PackedStringArray(["hold the line", "two words"]),
		"the phrases round-trip")
	assert_almost_eq(copy.damage_per_word, 0.25, 0.0001, "damage per word round-trips")
	assert_almost_eq(copy.phrase_time, 9.5, 0.0001, "phrase time round-trips")
	assert_eq(copy.words_per_phase, 5, "words per phase round-trips")


func test_typing_reward_def_defaults() -> void:
	var def := TypingRewardDef.new()
	assert_eq(def.tier, 0, "tier starts unset")
	assert_eq(def.banner, "", "banner starts empty")
	assert_eq(def.rewards.size(), 0, "no rewards start authored")


func test_typing_reward_def_kind_order() -> void:
	assert_eq(TypingRewardDef.Kind.BANNER, 0, "BANNER is first")
	assert_eq(TypingRewardDef.Kind.SHIELD, 1, "SHIELD follows BANNER")
	assert_eq(TypingRewardDef.Kind.ABILITY, 2, "ABILITY follows SHIELD")
	assert_eq(TypingRewardDef.Kind.MULT_BOOST, 3, "MULT_BOOST is last")
	assert_eq(TypingRewardDef.Kind.values().size(), 4, "exactly four kinds ship")


func test_typing_reward_def_values_duplicate() -> void:
	var def := TypingRewardDef.new()
	def.tier = 2
	def.banner = "HOT"
	def.rewards = [
		{"kind": TypingRewardDef.Kind.SHIELD, "amount": 1, "ability": &""},
		{"kind": TypingRewardDef.Kind.ABILITY, "amount": 0, "ability": &"mend"},
	]
	var copy := def.duplicate(true) as TypingRewardDef
	assert_not_null(copy, "a reward resource duplicates")
	if copy == null:
		return
	assert_eq(copy.tier, 2, "the tier round-trips")
	assert_eq(copy.banner, "HOT", "the banner round-trips")
	assert_eq(copy.rewards.size(), 2, "both reward entries round-trip")
	assert_eq(int(copy.rewards[0]["kind"]), TypingRewardDef.Kind.SHIELD,
		"the first reward kind round-trips")
	assert_eq(int(copy.rewards[0]["amount"]), 1, "the first reward amount round-trips")
	assert_eq(copy.rewards[1]["ability"], &"mend", "the ability word round-trips")


func test_typing_mechanic_rules_returns_independent_copies() -> void:
	var first := TypingMechanicRules.rules_for(TypingPhaseDef.Mechanic.BROADSIDE)
	first["simultaneous"] = 99
	first["sequential"] = true
	var second := TypingMechanicRules.rules_for(TypingPhaseDef.Mechanic.BROADSIDE)
	assert_eq(int(second["simultaneous"]), 3, "mutating one row leaves the next row intact")
	assert_false(bool(second["sequential"]), "mutating a default leaves the next row intact")


func test_typing_mechanic_rules_bonus_word_for_band_and_wrap() -> void:
	var words := PackedStringArray(["cat", "four", "tiny", "medium", "go", "a"])
	assert_eq(TypingMechanicRules.bonus_word_for(words, 0), "cat", "the first 3-4 letter word")
	assert_eq(TypingMechanicRules.bonus_word_for(words, 1), "four", "bank order is preserved")
	assert_eq(TypingMechanicRules.bonus_word_for(words, 2), "tiny", "the last candidate")
	assert_eq(TypingMechanicRules.bonus_word_for(words, 3), "cat", "an index past the end wraps")
	assert_eq(TypingMechanicRules.bonus_word_for(words, -1), "tiny", "a negative index wraps back")
	assert_eq(TypingMechanicRules.bonus_word_for(PackedStringArray(["medium", "go"]), 0), "",
		"a bank without a 3-4 letter word returns empty")


func test_typing_mechanic_rules_phrase_words_strips_trailing_words() -> void:
	assert_eq(TypingMechanicRules.phrase_words("Hold, the line."),
		PackedStringArray(["Hold,", "the", "line"]),
		"only a trailing period is stripped and empty tokens are dropped")
	assert_eq(TypingMechanicRules.phrase_words("  two   spaces  "),
		PackedStringArray(["two", "spaces"]), "extra whitespace is dropped")
	assert_eq(TypingMechanicRules.phrase_words(""), PackedStringArray(),
		"an empty phrase has no words")


func test_typing_carrier_setup_resets_state() -> void:
	var carrier := _carrier()
	carrier.setup(42, null, "alpha", Vector2(10, 20), Vector2(100, 20), 40.0, &"mend")
	assert_eq(carrier.target_id, 42, "setup stores the target id")
	assert_null(carrier.enemy, "a null enemy stays null")
	assert_eq(carrier.word, "alpha", "setup stores the word")
	assert_eq(carrier.ability, &"mend", "setup stores the ability")
	assert_almost_eq(carrier.age, 0.0, 0.0001, "setup restarts the age")
	assert_almost_eq(carrier.speed_scale, 1.0, 0.0001, "setup resets the speed scale")
	assert_false(carrier.locked, "setup unlocks the carrier")
	assert_eq(carrier.modulate, Color.WHITE, "setup restores full brightness")
	assert_eq(carrier.position, Vector2(10, 20), "setup starts the carrier at the spawn")


func test_typing_carrier_advance_follows_the_straight_approach() -> void:
	var carrier := _carrier()
	carrier.setup(1, null, "ab", Vector2.ZERO, Vector2(100, 0), 50.0)
	carrier.advance(1.0)
	assert_almost_eq(carrier.age, 1.0, 0.0001, "advance ages by the delta")
	assert_almost_eq(carrier.position.x, 50.0, 0.001, "the default approach moves at speed")
	carrier.speed_scale = 2.0
	carrier.advance(0.25)
	assert_almost_eq(carrier.age, 1.5, 0.0001, "speed scale multiplies the age")
	assert_almost_eq(carrier.position.x, 75.0, 0.001, "speed scale moves the position too")


func test_typing_carrier_locked_dims_then_restores() -> void:
	var carrier := _carrier()
	carrier.setup(1, null, "ab", Vector2.ZERO, Vector2(100, 0), 10.0)
	carrier.set_locked(true)
	assert_true(carrier.locked, "locking sets the flag")
	assert_almost_eq(carrier.modulate.a, TypingCarrier.LOCKED_ALPHA, 0.0001,
		"a locked carrier dims to the locked alpha")
	carrier.set_locked(false)
	assert_false(carrier.locked, "unlocking clears the flag")
	assert_eq(carrier.modulate, Color.WHITE, "unlocking restores full brightness")


func test_typing_carrier_ability_setup_carries_no_enemy() -> void:
	var carrier := _carrier()
	carrier.setup_ability(7, &"purge", "hex", Vector2(5, 5), Vector2(25, 5), 20.0)
	assert_eq(carrier.target_id, 7, "the ability carrier keeps its id")
	assert_eq(carrier.ability, &"purge", "the ability word is stored")
	assert_eq(carrier.word, "hex", "the ability carrier keeps a word")
	assert_null(carrier.enemy, "an ability carrier has no enemy def")
	assert_eq(carrier.position, Vector2(5, 5), "an ability carrier starts at its spawn")


func test_typing_autopilot_empty_text_types_nothing() -> void:
	var bot := TypingAutopilot.new()
	bot.setup(SeededRng.new(1), 60.0, 0.0)
	assert_eq(bot.chars_for_tick("", 1.0), PackedStringArray(),
		"an empty target produces no keys")
	assert_eq(bot.chars_for_tick("abc", 0.0), PackedStringArray(),
		"a zero delta produces no keys")


func test_typing_autopilot_types_at_requested_rate() -> void:
	var bot := TypingAutopilot.new()
	bot.setup(SeededRng.new(4), 60.0, 0.0)
	assert_eq(bot.chars_for_tick("abcdefgh", 0.5), PackedStringArray(["a", "b"]),
		"60 wpm is five characters a second")
	assert_eq("".join(bot.chars_for_tick("xyz", 1.0)), "xyz",
		"new target text restarts from its first character")


func test_typing_autopilot_full_mistake_rate_never_consumes() -> void:
	var bot := TypingAutopilot.new()
	bot.setup(SeededRng.new(3), 60.0, 1.0)
	var first := bot.chars_for_tick("aaa", 1.0)
	var second := bot.chars_for_tick("aaa", 1.0)
	assert_eq(first.size(), 1, "a mistake emits exactly one key")
	assert_eq(second.size(), 1, "the expected letter is retried next tick")
	assert_ne(first[0], "a", "a wrong letter is never the expected letter")
	assert_ne(second[0], "a", "every tick keeps the wrong-letter guarantee")


func test_typing_autopilot_clamps_setup_values() -> void:
	var slow := TypingAutopilot.new()
	slow.setup(SeededRng.new(5), -60.0, 0.0)
	assert_eq(slow.chars_for_tick("abc", 1.0), PackedStringArray(),
		"a negative wpm clamps to zero")
	var sloppy := TypingAutopilot.new()
	sloppy.setup(SeededRng.new(5), 60.0, 2.0)
	var typed := sloppy.chars_for_tick("a", 1.0)
	assert_eq(typed.size(), 1, "an oversized mistake rate still types")
	assert_ne(typed[0], "a", "an oversized mistake rate clamps to one")
	var tidy := TypingAutopilot.new()
	tidy.setup(SeededRng.new(5), 60.0, -1.0)
	assert_eq(tidy.chars_for_tick("aa", 1.0), PackedStringArray(["a", "a"]),
		"a negative mistake rate clamps to zero")
