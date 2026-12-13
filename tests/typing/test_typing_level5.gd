extends GutTest
## TYP-L5 contract tests: the Hive Forge typing segments attached to stage 5.
## Pure data tests: the stage, the segment resources and the two bosses.

const STAGE := preload("res://data/stages/stage_5.tres")
const BANK := preload("res://data/typing/words/hive_forge.tres")
const MID_BOSS := preload("res://data/bosses/hive_guardian.tres")
const END_BOSS := preload("res://data/bosses/forge_core.tres")

const HEX := TypingSegmentDef.Approach.HEX
const TIME := TypingSegmentDef.Trigger.TIME
const MID_BOSS_PHASE := TypingSegmentDef.Trigger.MID_BOSS_PHASE
const BOSS_PHASE := TypingSegmentDef.Trigger.BOSS_PHASE


func _segments() -> Array[TypingSegmentDef]:
	return STAGE.typing_segments


func _segments_for(trigger: TypingSegmentDef.Trigger) -> Array[TypingSegmentDef]:
	var found: Array[TypingSegmentDef] = []
	for segment in _segments():
		if segment.trigger == trigger:
			found.append(segment)
	return found


func _boss_segment(trigger: TypingSegmentDef.Trigger) -> TypingSegmentDef:
	for segment in _segments():
		if segment.trigger == trigger:
			return segment
	return null


func _assert_phrase(phrase: String, min_words: int, max_words: int, min_chars: int, max_chars: int) -> void:
	assert_true(phrase.ends_with("."), "%s ends with one period" % phrase)
	assert_false(phrase.ends_with(".."), "%s has no doubled period" % phrase)
	assert_gte(phrase.length(), min_chars, "%s is long enough" % phrase)
	assert_lte(phrase.length(), max_chars, "%s is short enough" % phrase)
	var words := phrase.split(" ", false)
	assert_gte(words.size(), min_words, "%s has enough words" % phrase)
	assert_lte(words.size(), max_words, "%s has few enough words" % phrase)
	for i in phrase.length():
		var code := phrase.unicode_at(i)
		var is_letter := (code >= 65 and code <= 90) or (code >= 97 and code <= 122)
		var is_space := code == 32
		var is_trailing_period := code == 46 and i == phrase.length() - 1
		assert_true(
			is_letter or is_space or is_trailing_period,
			"%s is plain ASCII letters, spaces and one trailing period" % phrase
		)


func test_stage_has_typing_segments() -> void:
	assert_not_null(STAGE, "stage 5 loads")
	var segments := _segments()
	assert_gte(segments.size(), 3, "stage 5 lists typing segments")
	assert_eq(_segments_for(TIME).size(), 2, "there are two TIME segments")
	assert_eq(_segments_for(MID_BOSS_PHASE).size(), 1, "there is one mid-boss segment")
	assert_eq(_segments_for(BOSS_PHASE).size(), 1, "there is one end-boss segment")


func test_all_segments_validate_clean() -> void:
	for segment in _segments():
		assert_not_null(segment, "segment loads")
		assert_eq(segment.validate(), PackedStringArray(), "%s validates cleanly" % segment.id)
		assert_not_null(segment.word_bank, "%s has a word bank" % segment.id)


func test_time_segments_use_level_bank_and_approach() -> void:
	var times := _segments_for(TIME)
	assert_gte(times.size(), 2, "both TIME segments are present")
	for segment in times:
		assert_eq(segment.word_bank, BANK, "%s uses the Hive Forge bank" % segment.id)
		assert_eq(segment.word_bank.id, &"hive_forge", "%s bank id matches" % segment.id)
		assert_eq(segment.approach, HEX, "%s uses the hex approach" % segment.id)
		assert_eq(segment.max_live_words, 4, "%s caps live words at four" % segment.id)
		assert_eq(segment.glyph_shot_rate, 1.0, "%s fires glyph shots at 1.0/s" % segment.id)
		assert_eq(segment.roster.size(), 3, "%s rosters three enemies" % segment.id)


func test_time_segment_roster_enemies_appear_in_stage_waves() -> void:
	var wave_ids := {}
	for wave in STAGE.waves:
		if wave.enemy != null:
			wave_ids[wave.enemy.id] = true
	assert_gt(wave_ids.size(), 0, "stage 5 waves name enemies")
	for segment in _segments_for(TIME):
		for enemy in segment.roster:
			assert_not_null(enemy, "%s roster entry loads" % segment.id)
			assert_true(
				wave_ids.has(enemy.id),
				"%s roster enemy %s appears in stage 5 waves" % [segment.id, enemy.id]
			)


func test_time_segments_fit_before_the_mid_boss() -> void:
	var times := _segments_for(TIME)
	assert_gte(times.size(), 1, "at least one TIME segment is present")
	for segment in times:
		assert_gte(segment.at_time, 5.0, "%s starts after the opening" % segment.id)
		assert_lte(
			segment.at_time + segment.duration,
			STAGE.duration - 15.0,
			"%s ends before the boss warning window" % segment.id
		)
	assert_lt(
		times[0].at_time + times[0].duration,
		STAGE.mid_boss_time,
		"the first TIME segment ends before the mid-boss arrives"
	)


func test_mid_boss_phase_is_valid() -> void:
	var segment := _boss_segment(MID_BOSS_PHASE)
	assert_not_null(segment, "the mid-boss segment is present")
	assert_eq(segment.trigger, MID_BOSS_PHASE, "it is a mid-boss segment")
	assert_lt(segment.phase_index, MID_BOSS.phases.size(), "its phase index is in range")
	assert_eq(segment.duration, 24.0, "it runs for 24 seconds")
	assert_eq(segment.approach, HEX, "it uses the hex approach")
	assert_eq(segment.word_bank.id, &"hive_forge", "it uses the Hive Forge bank")
	assert_eq(segment.roster.size(), 3, "it rosters three enemies")
	assert_eq(segment.max_live_words, 3, "it caps live words at three")
	assert_not_null(segment.phase, "it has a typing phase")
	assert_eq(segment.phase.mechanic, TypingPhaseDef.Mechanic.PISTON, "the mechanic is PISTON")
	assert_eq(segment.phase.phrases.size(), 4, "it has four phrases")
	for phrase in segment.phase.phrases:
		_assert_phrase(phrase, 3, 5, 18, 40)
	assert_almost_eq(segment.phase.damage_per_word, 0.12, 0.0001, "damage per word is 0.12")
	assert_almost_eq(segment.phase.phrase_time, 18.0, 0.0001, "phrase time is 18 seconds")
	assert_eq(segment.phase.words_per_phase, 3, "three words clear the phase")
	assert_not_null(segment.phase.fail_pattern, "the fail pattern is set")


func test_end_boss_phase_is_valid() -> void:
	var segment := _boss_segment(BOSS_PHASE)
	assert_not_null(segment, "the end-boss segment is present")
	assert_eq(segment.trigger, BOSS_PHASE, "it is an end-boss segment")
	assert_lt(segment.phase_index, END_BOSS.phases.size(), "its phase index is in range")
	assert_eq(segment.duration, 30.0, "it runs for 30 seconds")
	assert_eq(segment.approach, HEX, "it uses the hex approach")
	assert_eq(segment.word_bank.id, &"hive_forge", "it uses the Hive Forge bank")
	assert_eq(segment.roster.size(), 3, "it rosters three enemies")
	assert_eq(segment.max_live_words, 4, "it caps live words at four")
	assert_not_null(segment.phase, "it has a typing phase")
	assert_eq(segment.phase.mechanic, TypingPhaseDef.Mechanic.CORE_CIPHER, "the mechanic is CORE_CIPHER")
	assert_eq(segment.phase.phrases.size(), 5, "it has five phrases")
	for phrase in segment.phase.phrases:
		_assert_phrase(phrase, 3, 6, 22, 48)
	assert_almost_eq(segment.phase.damage_per_word, 0.1, 0.0001, "damage per word is 0.10")
	assert_almost_eq(segment.phase.phrase_time, 22.0, 0.0001, "phrase time is 22 seconds")
	assert_eq(segment.phase.words_per_phase, 4, "four words clear the phase")
	assert_not_null(segment.phase.fail_pattern, "the fail pattern is set")


func test_segment_ids_unique_and_prefixed() -> void:
	var seen := {}
	for segment in _segments():
		var id := String(segment.id)
		assert_true(id.begins_with("l5_"), "%s is prefixed l5_" % id)
		assert_false(seen.has(id), "%s is unique" % id)
		seen[id] = true
	assert_true(seen.has("l5_time"), "the first TIME segment id is present")
	assert_true(seen.has("l5_time2"), "the second TIME segment id is present")
	assert_true(seen.has("l5_mid_boss"), "the mid-boss segment id is present")
	assert_true(seen.has("l5_end_boss"), "the end-boss segment id is present")
