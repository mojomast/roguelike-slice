extends GutTest
## TYP-L4 contract tests: the Cel Shock (level 4) typing segments and the boss
## phases they drive. Pure data: no nodes, input or rendering.

const STAGE_PATH := "res://data/stages/stage_4.tres"
const BANK_PATH := "res://data/typing/words/cel_shock.tres"
const TIME_PATH := "res://data/typing/segments/l4_time.tres"
const TIME2_PATH := "res://data/typing/segments/l4_time2.tres"
const MID_PATH := "res://data/typing/segments/l4_mid_boss.tres"
const END_PATH := "res://data/typing/segments/l4_end_boss.tres"

const MIN_START_TIME := 5.0
const STAGE_TAIL_MARGIN := 15.0
const TIME_DURATION := 16.0
const TIME_MAX_LIVE := 4
const TIME_GLYPH_RATE := 1.0
const ROSTER_SIZE := 3

const MID_DURATION := 24.0
const MID_MAX_LIVE := 3
const MID_PHRASE_COUNT := 4
const MID_MIN_WORDS := 3
const MID_MAX_WORDS := 5
const MID_MIN_CHARS := 18
const MID_MAX_CHARS := 40

const END_DURATION := 30.0
const END_MAX_LIVE := 4
const END_PHRASE_COUNT := 5
const END_MIN_WORDS := 3
const END_MAX_WORDS := 6
const END_MIN_CHARS := 22
const END_MAX_CHARS := 48


func _stage() -> StageDef:
	var stage := load(STAGE_PATH) as StageDef
	assert_not_null(stage, "stage_4 loads as a StageDef")
	return stage


func _segment(path: String) -> TypingSegmentDef:
	var seg := load(path) as TypingSegmentDef
	assert_not_null(seg, "%s loads as a TypingSegmentDef" % path)
	return seg


func _segments_with_trigger(stage: StageDef, trigger: TypingSegmentDef.Trigger) -> Array[TypingSegmentDef]:
	var found: Array[TypingSegmentDef] = []
	for seg in stage.typing_segments:
		if seg != null and seg.trigger == trigger:
			found.append(seg)
	return found


func _word_count(phrase: String) -> int:
	return phrase.split(" ", false).size()


func _is_plain_phrase(phrase: String) -> bool:
	if phrase.length() == 0 or not phrase.ends_with("."):
		return false
	if phrase.count(".") != 1:
		return false
	for i in phrase.length():
		var code := phrase.unicode_at(i)
		var is_letter := (code >= 65 and code <= 90) or (code >= 97 and code <= 122)
		var is_space := code == 32
		var is_period := code == 46
		if not (is_letter or is_space or is_period):
			return false
	return true


func test_stage_has_typing_segments() -> void:
	var stage := _stage()
	assert_not_null(stage.typing_segments, "stage_4 has a typing_segments array")
	assert_gt(stage.typing_segments.size(), 0, "stage_4 lists at least one typing segment")
	assert_gt(
		_segments_with_trigger(stage, TypingSegmentDef.Trigger.TIME).size(),
		0,
		"stage_4 has a TIME typing segment"
	)
	assert_gt(
		_segments_with_trigger(stage, TypingSegmentDef.Trigger.MID_BOSS_PHASE).size(),
		0,
		"stage_4 has a mid-boss typing segment"
	)
	assert_gt(
		_segments_with_trigger(stage, TypingSegmentDef.Trigger.BOSS_PHASE).size(),
		0,
		"stage_4 has an end-boss typing segment"
	)


func test_all_segments_validate_clean() -> void:
	var stage := _stage()
	assert_gt(stage.typing_segments.size(), 0, "there are segments to validate")
	for seg in stage.typing_segments:
		assert_not_null(seg, "every listed segment loads")
		assert_eq(seg.validate(), PackedStringArray(), "segment %s validates" % seg.id)


func test_time_segments_use_level_bank_and_approach() -> void:
	var stage := _stage()
	var bank := load(BANK_PATH) as WordBankDef
	assert_not_null(bank, "the Cel Shock bank loads")
	var times := _segments_with_trigger(stage, TypingSegmentDef.Trigger.TIME)
	assert_gte(times.size(), 2, "level 4 has both authored TIME segments")
	for seg in times:
		assert_eq(seg.approach, TypingSegmentDef.Approach.PANELS, "%s uses PANELS" % seg.id)
		assert_not_null(seg.word_bank, "%s has a word bank" % seg.id)
		assert_eq(seg.word_bank.id, bank.id, "%s uses the Cel Shock bank" % seg.id)
		assert_almost_eq(seg.duration, TIME_DURATION, 0.001, "%s lasts 16s" % seg.id)
		assert_eq(seg.max_live_words, TIME_MAX_LIVE, "%s caps live words" % seg.id)
		assert_almost_eq(seg.glyph_shot_rate, TIME_GLYPH_RATE, 0.001, "%s glyph rate" % seg.id)
		assert_eq(seg.roster.size(), ROSTER_SIZE, "%s has a three-enemy roster" % seg.id)


func test_time_segment_roster_enemies_appear_in_stage_waves() -> void:
	var stage := _stage()
	var wave_enemy_ids := {}
	for wave in stage.waves:
		assert_not_null(wave, "stage waves load")
		assert_not_null(wave.enemy, "every stage wave names an enemy")
		wave_enemy_ids[wave.enemy.id] = true
	assert_gt(wave_enemy_ids.size(), 0, "stage_4 has enemies in its waves")
	for seg in _segments_with_trigger(stage, TypingSegmentDef.Trigger.TIME):
		assert_gt(seg.roster.size(), 0, "%s has a roster" % seg.id)
		for enemy in seg.roster:
			assert_not_null(enemy, "%s roster entries load" % seg.id)
			assert_true(
				wave_enemy_ids.has(enemy.id),
				"%s roster enemy %s appears in stage_4 waves" % [seg.id, enemy.id]
			)


func test_time_segments_fit_before_the_mid_boss() -> void:
	var stage := _stage()
	assert_not_null(stage.mid_boss, "stage_4 has a mid boss")
	var times := _segments_with_trigger(stage, TypingSegmentDef.Trigger.TIME)
	assert_gt(times.size(), 0, "there is a TIME segment to place")
	for seg in times:
		assert_gte(seg.at_time, MIN_START_TIME, "%s starts after the opening" % seg.id)
		assert_lte(
			seg.at_time + seg.duration,
			stage.duration - STAGE_TAIL_MARGIN,
			"%s ends before the stage tail" % seg.id
		)
	var first := times[0]
	assert_true(
		first.at_time + first.duration < stage.mid_boss_time,
		"the first TIME segment (%.1fs) ends before the mid boss at %.1fs"
		% [first.at_time + first.duration, stage.mid_boss_time]
	)


func test_mid_boss_phase_is_valid() -> void:
	var stage := _stage()
	assert_not_null(stage.mid_boss, "stage_4 has a mid boss")
	var mids := _segments_with_trigger(stage, TypingSegmentDef.Trigger.MID_BOSS_PHASE)
	assert_eq(mids.size(), 1, "exactly one mid-boss segment")
	var seg := mids[0]
	assert_eq(seg.id, &"l4_mid_boss", "the mid-boss segment is l4_mid_boss")
	assert_lt(seg.phase_index, stage.mid_boss.phases.size(), "phase_index is in range")
	assert_almost_eq(seg.duration, MID_DURATION, 0.001, "the mid-boss segment lasts 24s")
	assert_eq(seg.approach, TypingSegmentDef.Approach.PANELS, "the mid-boss segment uses PANELS")
	assert_eq(seg.max_live_words, MID_MAX_LIVE, "the mid-boss segment caps live words")
	assert_not_null(seg.phase, "the mid-boss segment has a phase")
	assert_eq(seg.phase.mechanic, TypingPhaseDef.Mechanic.WIND_DOWN, "the phase is WIND_DOWN")
	assert_eq(seg.phase.phrases.size(), MID_PHRASE_COUNT, "the phase has four phrases")
	for phrase in seg.phase.phrases:
		assert_true(_is_plain_phrase(phrase), "phrase is plain ASCII with a period: %s" % phrase)
		assert_between(_word_count(phrase), MID_MIN_WORDS, MID_MAX_WORDS, "phrase word count")
		assert_between(phrase.length(), MID_MIN_CHARS, MID_MAX_CHARS, "phrase length")
	assert_not_null(seg.phase.fail_pattern, "the phase names a fail pattern")


func test_end_boss_phase_is_valid() -> void:
	var stage := _stage()
	assert_not_null(stage.boss, "stage_4 has an end boss")
	var ends := _segments_with_trigger(stage, TypingSegmentDef.Trigger.BOSS_PHASE)
	assert_eq(ends.size(), 1, "exactly one end-boss segment")
	var seg := ends[0]
	assert_eq(seg.id, &"l4_end_boss", "the end-boss segment is l4_end_boss")
	assert_lt(seg.phase_index, stage.boss.phases.size(), "phase_index is in range")
	assert_eq(
		seg.phase_index,
		stage.boss.phases.size() - 1,
		"the segment rides the last boss phase"
	)
	assert_almost_eq(seg.duration, END_DURATION, 0.001, "the end-boss segment lasts 30s")
	assert_eq(seg.approach, TypingSegmentDef.Approach.PANELS, "the end-boss segment uses PANELS")
	assert_eq(seg.max_live_words, END_MAX_LIVE, "the end-boss segment caps live words")
	assert_not_null(seg.phase, "the end-boss segment has a phase")
	assert_eq(seg.phase.mechanic, TypingPhaseDef.Mechanic.REDACTION, "the phase is REDACTION")
	assert_eq(seg.phase.phrases.size(), END_PHRASE_COUNT, "the phase has five phrases")
	for phrase in seg.phase.phrases:
		assert_true(_is_plain_phrase(phrase), "phrase is plain ASCII with a period: %s" % phrase)
		assert_between(_word_count(phrase), END_MIN_WORDS, END_MAX_WORDS, "phrase word count")
		assert_between(phrase.length(), END_MIN_CHARS, END_MAX_CHARS, "phrase length")
	assert_not_null(seg.phase.fail_pattern, "the phase names a fail pattern")


func test_segment_ids_unique_and_prefixed() -> void:
	var stage := _stage()
	assert_gt(stage.typing_segments.size(), 0, "there are segment ids to check")
	var seen := {}
	for seg in stage.typing_segments:
		assert_not_null(seg, "every segment loads")
		var id := String(seg.id)
		assert_true(id.begins_with("l4_"), "segment id %s starts with l4_" % id)
		assert_false(seen.has(id), "segment id %s is unique" % id)
		seen[id] = true
