extends GutTest
## Contract tests for TypingEngine. Each test drives the pure engine directly:
## no nodes, no input, no rendering.

var tiers := PackedInt32Array([5, 10, 20, 35, 50])


func _profile(rule: int) -> TypingDifficultyDef:
	var p := TypingDifficultyDef.new()
	p.id = &"test"
	p.mistake_rule = rule
	p.combo_tiers = tiers
	return p


## Finishes `count` one-letter words, each awarding 10 chips and +1 combo.
func _complete_single_letter_words(engine: TypingEngine, count: int) -> void:
	for i in count:
		var id := engine.add_target("a")
		assert_gt(id, 0, "single-letter target accepted")
		var result := engine.feed("a")
		assert_true(bool(result["completed"]), "single-letter word completes")


func test_first_letter_locks_target() -> void:
	var engine := TypingEngine.new()
	engine.setup(_profile(TypingDifficultyDef.MistakeRule.NONE))
	watch_signals(engine)
	var id := engine.add_target("cat")
	assert_eq(id, 1)
	var result := engine.feed("c")
	assert_true(bool(result["accepted"]))
	assert_false(bool(result["mistake"]))
	assert_eq(engine.locked(), id)
	assert_eq(engine.progress(id), 1)
	assert_eq(engine.next_expected(), "a")
	assert_signal_emitted_with_parameters(engine, "target_locked", [id])
	assert_signal_emitted_with_parameters(engine, "letter_accepted", [id, 0, "c"])


func test_unique_first_letters_rejects_collision() -> void:
	var engine := TypingEngine.new()
	engine.setup(_profile(TypingDifficultyDef.MistakeRule.NONE))
	var first := engine.add_target("cat")
	assert_eq(first, 1)
	assert_eq(engine.add_target("car"), -1, "same first letter is rejected")
	assert_gt(engine.add_target("dog"), 0, "different first letter is accepted")
	engine.allow_shared_first = true
	assert_gt(engine.add_target("cow"), 0, "sharing is allowed when opted in")
	assert_eq(engine.targets().size(), 3)


func test_most_urgent_target_wins_shared_letter() -> void:
	var engine := TypingEngine.new()
	engine.setup(_profile(TypingDifficultyDef.MistakeRule.NONE))
	engine.allow_shared_first = true
	var low := engine.add_target("cat", 0.2)
	var high := engine.add_target("cow", 0.9)
	var tie := engine.add_target("cup", 0.9)
	var result := engine.feed("c")
	assert_eq(int(result["target"]), high)
	assert_eq(engine.locked(), high)
	assert_eq(engine.progress(high), 1)
	assert_eq(engine.progress(low), 0)
	assert_eq(engine.progress(tie), 0)


func test_super_easy_any_key_is_correct() -> void:
	var engine := TypingEngine.new()
	var profile := _profile(TypingDifficultyDef.MistakeRule.RESET)
	profile.any_key_counts = true
	engine.setup(profile)
	watch_signals(engine)
	var id := engine.add_target("cat")
	var result := engine.feed("z")
	assert_true(bool(result["accepted"]))
	assert_false(bool(result["mistake"]))
	assert_eq(engine.locked(), id)
	assert_eq(engine.progress(id), 1)
	assert_signal_emitted_with_parameters(engine, "letter_accepted", [id, 0, "c"])
	engine.feed("q")
	result = engine.feed("x")
	assert_true(bool(result["completed"]), "three keys finish the word")
	assert_eq(engine.mistakes_total, 0)
	assert_eq(engine.combo, 1)


func test_easy_mistake_keeps_combo_until_three() -> void:
	var engine := TypingEngine.new()
	var profile := _profile(TypingDifficultyDef.MistakeRule.STEP_AFTER_N)
	profile.mistakes_before_step = 3
	engine.setup(profile)
	_complete_single_letter_words(engine, 5)
	assert_eq(engine.combo, 5)
	assert_eq(engine.tier(), 1)
	assert_true(bool(engine.feed("z")["mistake"]))
	assert_eq(engine.combo, 5, "one mistake keeps the combo")
	assert_true(bool(engine.feed("z")["mistake"]))
	assert_eq(engine.combo, 5, "two mistakes keep the combo")
	assert_true(bool(engine.feed("z")["mistake"]))
	assert_eq(engine.combo, 0, "the third consecutive mistake steps down a tier")
	assert_eq(engine.tier(), 0)


func test_medium_mistake_drops_one_tier() -> void:
	var engine := TypingEngine.new()
	engine.setup(_profile(TypingDifficultyDef.MistakeRule.STEP))
	_complete_single_letter_words(engine, 10)
	assert_eq(engine.combo, 10)
	assert_eq(engine.tier(), 2)
	assert_true(bool(engine.feed("z")["mistake"]))
	assert_eq(engine.combo, 5, "STEP drops to the start of the previous tier")
	assert_eq(engine.tier(), 1)


func test_hard_mistake_resets_word_and_combo() -> void:
	var engine := TypingEngine.new()
	var profile := _profile(TypingDifficultyDef.MistakeRule.RESET)
	profile.mistake_resets_word = true
	engine.setup(profile)
	_complete_single_letter_words(engine, 5)
	assert_eq(engine.combo, 5)
	var id := engine.add_target("cat")
	engine.feed("c")
	assert_eq(engine.progress(id), 1)
	var result := engine.feed("z")
	assert_true(bool(result["mistake"]))
	assert_eq(engine.combo, 0, "RESET clears the combo")
	assert_eq(engine.progress(id), 0, "the word restarts")
	assert_eq(engine.locked(), 0, "the reset releases the lock")


func test_deflected_key_is_not_a_mistake() -> void:
	var engine := TypingEngine.new()
	engine.setup(_profile(TypingDifficultyDef.MistakeRule.RESET))
	var id := engine.add_target("cat")
	var result := engine.feed("z", true)
	assert_false(bool(result["accepted"]))
	assert_false(bool(result["mistake"]))
	assert_eq(engine.locked(), 0)
	assert_eq(engine.progress(id), 0)
	engine.feed("c")
	result = engine.feed("z", true)
	assert_false(bool(result["accepted"]))
	assert_false(bool(result["mistake"]))
	assert_eq(engine.progress(id), 1)
	assert_eq(engine.locked(), id)
	result = engine.feed("a", true)
	assert_true(bool(result["accepted"]), "a matching deflected key is still typed")
	assert_eq(engine.progress(id), 2)
	assert_eq(engine.mistakes_total, 0)


func test_phrase_words_complete_in_order() -> void:
	var engine := TypingEngine.new()
	engine.setup(_profile(TypingDifficultyDef.MistakeRule.NONE))
	watch_signals(engine)
	var phrase_id := engine.add_phrase(PackedStringArray(["alpha", "beta", "gamma"]))
	var ids := engine.targets()
	assert_eq(ids.size(), 3, "all phrase words are live targets")
	var alpha := ids[0]
	var beta := ids[1]
	var gamma := ids[2]
	assert_true(bool(engine.feed("g")["mistake"]), "gamma is not lockable yet")
	for ch in ["a", "l", "p", "h", "a"]:
		engine.feed(ch)
	assert_eq(engine.targets().size(), 2)
	assert_eq(engine.combo, 1)
	assert_false(engine.targets().has(alpha))
	assert_true(bool(engine.feed("a")["mistake"]), "gamma still is not lockable")
	for ch in ["b", "e", "t", "a"]:
		engine.feed(ch)
	assert_eq(engine.locked(), 0)
	assert_eq(engine.combo, 2)
	for ch in ["g", "a", "m", "m", "a"]:
		engine.feed(ch)
	assert_eq(engine.targets().size(), 0)
	assert_eq(engine.combo, 3)
	assert_eq(engine.chips, 215, "140 word chips plus a 75 chip phrase bonus")
	assert_signal_emitted(engine, "phrase_completed")
	assert_signal_emitted_with_parameters(engine, "phrase_completed", [phrase_id, "alpha beta gamma"])
	assert_eq(engine.progress(gamma), 0, "completed target is gone")


func test_combo_tiers_and_chips_mult_score() -> void:
	var engine := TypingEngine.new()
	engine.setup(_profile(TypingDifficultyDef.MistakeRule.NONE))
	_complete_single_letter_words(engine, 4)
	assert_eq(engine.combo, 4)
	assert_eq(engine.tier(), 0)
	_complete_single_letter_words(engine, 1)
	assert_eq(engine.combo, 5)
	assert_eq(engine.tier(), 1)
	assert_eq(engine.chips, 50)
	assert_almost_eq(engine.mult(), 1.6, 0.0001)
	assert_eq(engine.score(), 80)
	_complete_single_letter_words(engine, 5)
	assert_eq(engine.combo, 10)
	assert_eq(engine.tier(), 2)
	assert_eq(engine.chips, 100)
	assert_almost_eq(engine.mult(), 2.2, 0.0001)
	assert_almost_eq(float(engine.score()), 220.0, 1.0)


func test_backspace_releases_lock() -> void:
	var engine := TypingEngine.new()
	engine.setup(_profile(TypingDifficultyDef.MistakeRule.RESET))
	watch_signals(engine)
	var id := engine.add_target("cat")
	engine.feed("c")
	assert_eq(engine.locked(), id)
	assert_eq(engine.progress(id), 1)
	engine.backspace()
	assert_eq(engine.locked(), 0)
	assert_eq(engine.progress(id), 1, "progress survives backspace")
	assert_eq(engine.mistakes_total, 0, "backspace is never a mistake")
	assert_signal_emitted_with_parameters(engine, "target_released", [id])
	var result := engine.feed("a")
	assert_true(bool(result["accepted"]))
	assert_eq(engine.locked(), id)
	assert_eq(engine.progress(id), 2)
	assert_eq(engine.next_expected(), "t")


func test_difficulty_resources_load() -> void:
	var super_easy: TypingDifficultyDef = load("res://data/typing/difficulty/super_easy.tres")
	assert_true(super_easy is TypingDifficultyDef)
	assert_eq(super_easy.id, &"super_easy")
	assert_true(super_easy.any_key_counts)
	assert_eq(super_easy.min_word_len, 3)
	assert_eq(super_easy.max_word_len, 5)
	assert_eq(super_easy.phrase_min_words, 2)
	assert_eq(super_easy.phrase_max_words, 3)
	assert_false(super_easy.case_sensitive)
	assert_false(super_easy.require_punctuation)
	assert_almost_eq(super_easy.approach_speed_mult, 0.5, 0.0001)
	assert_almost_eq(super_easy.glyph_shot_rate_mult, 0.4, 0.0001)
	assert_eq(super_easy.mistake_rule, TypingDifficultyDef.MistakeRule.NONE)
	assert_false(super_easy.mistake_resets_word)
	assert_almost_eq(super_easy.target_wpm, 10.0, 0.0001)

	var easy: TypingDifficultyDef = load("res://data/typing/difficulty/easy.tres")
	assert_true(easy is TypingDifficultyDef)
	assert_eq(easy.id, &"easy")
	assert_false(easy.any_key_counts)
	assert_eq(easy.min_word_len, 3)
	assert_eq(easy.max_word_len, 6)
	assert_eq(easy.phrase_min_words, 2)
	assert_eq(easy.phrase_max_words, 4)
	assert_false(easy.case_sensitive)
	assert_false(easy.require_punctuation)
	assert_almost_eq(easy.approach_speed_mult, 0.75, 0.0001)
	assert_almost_eq(easy.glyph_shot_rate_mult, 0.7, 0.0001)
	assert_eq(easy.mistake_rule, TypingDifficultyDef.MistakeRule.STEP_AFTER_N)
	assert_eq(easy.mistakes_before_step, 3)
	assert_false(easy.mistake_resets_word)
	assert_almost_eq(easy.target_wpm, 20.0, 0.0001)

	var medium: TypingDifficultyDef = load("res://data/typing/difficulty/medium.tres")
	assert_true(medium is TypingDifficultyDef)
	assert_eq(medium.id, &"medium")
	assert_false(medium.any_key_counts)
	assert_eq(medium.min_word_len, 4)
	assert_eq(medium.max_word_len, 9)
	assert_eq(medium.phrase_min_words, 3)
	assert_eq(medium.phrase_max_words, 5)
	assert_false(medium.case_sensitive)
	assert_false(medium.require_punctuation)
	assert_almost_eq(medium.approach_speed_mult, 1.0, 0.0001)
	assert_almost_eq(medium.glyph_shot_rate_mult, 1.0, 0.0001)
	assert_eq(medium.mistake_rule, TypingDifficultyDef.MistakeRule.STEP)
	assert_false(medium.mistake_resets_word)
	assert_almost_eq(medium.target_wpm, 35.0, 0.0001)

	var hard: TypingDifficultyDef = load("res://data/typing/difficulty/hard.tres")
	assert_true(hard is TypingDifficultyDef)
	assert_eq(hard.id, &"hard")
	assert_false(hard.any_key_counts)
	assert_eq(hard.min_word_len, 5)
	assert_eq(hard.max_word_len, 12)
	assert_eq(hard.phrase_min_words, 4)
	assert_eq(hard.phrase_max_words, 8)
	assert_true(hard.case_sensitive)
	assert_true(hard.require_punctuation)
	assert_almost_eq(hard.approach_speed_mult, 1.3, 0.0001)
	assert_almost_eq(hard.glyph_shot_rate_mult, 1.3, 0.0001)
	assert_eq(hard.mistake_rule, TypingDifficultyDef.MistakeRule.RESET)
	assert_true(hard.mistake_resets_word)
	assert_almost_eq(hard.target_wpm, 55.0, 0.0001)

	for p: TypingDifficultyDef in [super_easy, easy, medium, hard]:
		assert_eq(p.combo_tiers, tiers)
