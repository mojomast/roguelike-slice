extends GutTest
## TYP-L3 contract tests: the Crimson Vein typing segments authored for
## stage_3. Pure data tests: load the stage and its segments, check every
## authored field against the level, its bosses and its wave roster.

const STAGE_PATH := "res://data/stages/stage_3.tres"
const MID_BOSS_PATH := "res://data/bosses/clot_colossus.tres"
const END_BOSS_PATH := "res://data/bosses/heart_of_the_vein.tres"
const BANK_ID := &"crimson_vein"
const CARRIER_ID := &"carrier"
const SEGMENT_PREFIX := "l3_"
const ROSTER_SIZE := 3
const TIME_MIN_START := 5.0
const TIME_BOSS_MARGIN := 15.0
const MID_PHRASE_COUNT := 4
const MID_MIN_WORDS := 3
const MID_MAX_WORDS := 5
const MID_MIN_CHARS := 18
const MID_MAX_CHARS := 40
const END_PHRASE_COUNT := 5
const END_MIN_WORDS := 3
const END_MAX_WORDS := 6
const END_MIN_CHARS := 22
const END_MAX_CHARS := 48


func _stage() -> StageDef:
	var stage := load(STAGE_PATH) as StageDef
	assert_not_null(stage, "stage_3 loads as a StageDef")
	return stage


func _segments() -> Array[TypingSegmentDef]:
	var stage := _stage()
	if stage == null:
		var empty: Array[TypingSegmentDef] = []
		return empty
	return stage.typing_segments


func _segment_for_trigger(trigger: TypingSegmentDef.Trigger) -> TypingSegmentDef:
	for seg in _segments():
		if seg.trigger == trigger:
			return seg
	return null


func _time_segments() -> Array[TypingSegmentDef]:
	var out: Array[TypingSegmentDef] = []
	for seg in _segments():
		if seg.trigger == TypingSegmentDef.Trigger.TIME:
			out.append(seg)
	return out


func _boss(path: String) -> BossDef:
	var boss := load(path) as BossDef
	assert_not_null(boss, "%s loads as a BossDef" % path)
	return boss


func _wave_enemy_ids() -> PackedStringArray:
	var ids := PackedStringArray()
	var stage := _stage()
	if stage == null:
		return ids
	for wave in stage.waves:
		if wave.enemy != null:
			ids.append(String(wave.enemy.id))
	return ids


func _boss_pattern_ids(boss: BossDef) -> PackedStringArray:
	var ids := PackedStringArray()
	if boss == null:
		return ids
	for phase in boss.phases:
		for pattern in phase.patterns:
			if pattern != null:
				ids.append(String(pattern.id))
	for part in boss.parts:
		for pattern in part.patterns:
			if pattern != null:
				ids.append(String(pattern.id))
	return ids


func _assert_plain_phrases(
	phase: TypingPhaseDef,
	count: int,
	min_words: int,
	max_words: int,
	min_chars: int,
	max_chars: int
) -> void:
	assert_not_null(phase, "the boss segment carries a phase")
	if phase == null:
		return
	assert_eq(phase.phrases.size(), count, "the phase has %d phrases" % count)
	for phrase in phase.phrases:
		var words := phrase.split(" ", false)
		assert_between(words.size(), min_words, max_words, "word count for: %s" % phrase)
		assert_between(phrase.length(), min_chars, max_chars, "length for: %s" % phrase)
		assert_true(phrase.ends_with("."), "phrase ends with one period: %s" % phrase)
		assert_eq(phrase.count("."), 1, "phrase has exactly one period: %s" % phrase)
		for i in phrase.length():
			var code := phrase.unicode_at(i)
			var letter := (code >= 65 and code <= 90) or (code >= 97 and code <= 122)
			var space := code == 32
			var final_period := code == 46 and i == phrase.length() - 1
			assert_true(
				letter or space or final_period,
				"phrase is plain ASCII letters and spaces: %s" % phrase
			)


func test_stage_has_typing_segments() -> void:
	var stage := _stage()
	assert_not_null(stage, "the Crimson Vein stage loads")
	var segments := _segments()
	assert_eq(segments.size(), 3, "the stage lists three typing segments")
	var ids: Array[StringName] = []
	for seg in segments:
		ids.append(seg.id)
	assert_has(ids, &"l3_time", "the stage has the time segment")
	assert_has(ids, &"l3_mid_boss", "the stage has the mid-boss segment")
	assert_has(ids, &"l3_end_boss", "the stage has the end-boss segment")


func test_all_segments_validate_clean() -> void:
	var segments := _segments()
	assert_eq(segments.size(), 3, "three segments are authored")
	for seg in segments:
		assert_not_null(seg, "every entry is a TypingSegmentDef")
		assert_eq(seg.validate(), PackedStringArray(), "segment %s validates cleanly" % seg.id)
		assert_not_null(seg.word_bank, "segment %s has a word bank" % seg.id)
		assert_gt(seg.duration, 0.0, "segment %s has a positive duration" % seg.id)


func test_time_segments_use_level_bank_and_approach() -> void:
	var times := _time_segments()
	assert_gt(times.size(), 0, "the stage has at least one TIME segment")
	for seg in times:
		assert_not_null(seg.word_bank, "segment %s has a word bank" % seg.id)
		if seg.word_bank != null:
			assert_eq(seg.word_bank.id, BANK_ID, "segment %s uses the crimson vein bank" % seg.id)
		assert_eq(
			seg.approach,
			TypingSegmentDef.Approach.VEINS,
			"segment %s uses the vein approach" % seg.id
		)
		assert_eq(seg.max_live_words, 4, "segment %s allows four live words" % seg.id)
		assert_almost_eq(seg.glyph_shot_rate, 1.0, 0.001, "segment %s keeps the base glyph rate" % seg.id)


func test_time_segment_roster_enemies_appear_in_stage_waves() -> void:
	var wave_ids := _wave_enemy_ids()
	assert_gt(wave_ids.size(), 0, "the stage has waves with enemies")
	for seg in _time_segments():
		assert_eq(seg.roster.size(), ROSTER_SIZE, "segment %s lists three enemies" % seg.id)
		for enemy in seg.roster:
			assert_not_null(enemy, "segment %s roster entry loads" % seg.id)
			if enemy == null:
				continue
			assert_ne(enemy.id, CARRIER_ID, "segment %s avoids the carrier" % seg.id)
			assert_has(wave_ids, String(enemy.id), "roster enemy %s is in the stage waves" % enemy.id)


func test_time_segments_fit_before_the_mid_boss() -> void:
	var stage := _stage()
	if stage == null:
		return
	assert_gt(stage.duration, TIME_BOSS_MARGIN, "the stage is long enough for a segment")
	var times := _time_segments()
	assert_gt(times.size(), 0, "the stage has at least one TIME segment")
	for i in times.size():
		var seg := times[i]
		assert_gte(seg.at_time, TIME_MIN_START, "segment %s starts after the opening" % seg.id)
		assert_lte(
			seg.at_time + seg.duration,
			stage.duration - TIME_BOSS_MARGIN,
			"segment %s ends inside the wave phase" % seg.id
		)
		if i == 0:
			assert_lt(
				seg.at_time + seg.duration,
				stage.mid_boss_time,
				"the first segment ends before the mid-boss arrives"
			)


func test_mid_boss_phase_is_valid() -> void:
	var seg := _segment_for_trigger(TypingSegmentDef.Trigger.MID_BOSS_PHASE)
	assert_not_null(seg, "the stage has a mid-boss typing segment")
	if seg == null:
		return
	var boss := _boss(MID_BOSS_PATH)
	if boss == null:
		return
	assert_eq(seg.id, &"l3_mid_boss", "the mid-boss segment has its stable id")
	assert_gte(seg.phase_index, 0, "the mid-boss phase index is not negative")
	assert_lt(seg.phase_index, boss.phases.size(), "the mid-boss phase index is in range")
	assert_almost_eq(seg.duration, 24.0, 0.001, "the mid-boss segment lasts 24 seconds")
	assert_eq(seg.approach, TypingSegmentDef.Approach.VEINS, "it uses the vein approach")
	assert_eq(seg.max_live_words, 3, "it allows three live words")
	assert_eq(seg.roster.size(), ROSTER_SIZE, "it lists three enemies")
	assert_not_null(seg.phase, "it carries a TypingPhaseDef")
	if seg.phase == null:
		return
	assert_eq(seg.phase.mechanic, TypingPhaseDef.Mechanic.CLOT_BURST, "it plays CLOT_BURST")
	assert_almost_eq(seg.phase.damage_per_word, 0.12, 0.001, "damage per word is 0.12")
	assert_almost_eq(seg.phase.phrase_time, 18.0, 0.001, "each phrase gets 18 seconds")
	assert_eq(seg.phase.words_per_phase, 3, "three words clear the phase")
	_assert_plain_phrases(
		seg.phase,
		MID_PHRASE_COUNT,
		MID_MIN_WORDS,
		MID_MAX_WORDS,
		MID_MIN_CHARS,
		MID_MAX_CHARS
	)
	assert_not_null(seg.phase.fail_pattern, "the mid-boss phase has a fail pattern")
	if seg.phase.fail_pattern != null:
		assert_has(
			_boss_pattern_ids(boss),
			String(seg.phase.fail_pattern.id),
			"the fail pattern belongs to the mid-boss"
		)


func test_end_boss_phase_is_valid() -> void:
	var seg := _segment_for_trigger(TypingSegmentDef.Trigger.BOSS_PHASE)
	assert_not_null(seg, "the stage has an end-boss typing segment")
	if seg == null:
		return
	var boss := _boss(END_BOSS_PATH)
	if boss == null:
		return
	assert_eq(seg.id, &"l3_end_boss", "the end-boss segment has its stable id")
	assert_eq(seg.phase_index, boss.phases.size() - 1, "it opens on the last boss phase")
	assert_almost_eq(seg.duration, 30.0, 0.001, "the end-boss segment lasts 30 seconds")
	assert_eq(seg.approach, TypingSegmentDef.Approach.VEINS, "it uses the vein approach")
	assert_eq(seg.max_live_words, 4, "it allows four live words")
	assert_eq(seg.roster.size(), ROSTER_SIZE, "it lists three enemies")
	assert_not_null(seg.phase, "it carries a TypingPhaseDef")
	if seg.phase == null:
		return
	assert_eq(seg.phase.mechanic, TypingPhaseDef.Mechanic.HEARTBEAT, "it plays HEARTBEAT")
	assert_almost_eq(seg.phase.damage_per_word, 0.1, 0.001, "damage per word is 0.10")
	assert_almost_eq(seg.phase.phrase_time, 22.0, 0.001, "each phrase gets 22 seconds")
	assert_eq(seg.phase.words_per_phase, 4, "four words clear the phase")
	_assert_plain_phrases(
		seg.phase,
		END_PHRASE_COUNT,
		END_MIN_WORDS,
		END_MAX_WORDS,
		END_MIN_CHARS,
		END_MAX_CHARS
	)
	assert_not_null(seg.phase.fail_pattern, "the end-boss phase has a fail pattern")
	if seg.phase.fail_pattern != null:
		assert_has(
			_boss_pattern_ids(boss),
			String(seg.phase.fail_pattern.id),
			"the fail pattern belongs to the end boss"
		)


func test_segment_ids_unique_and_prefixed() -> void:
	var seen := PackedStringArray()
	for seg in _segments():
		var id := String(seg.id)
		assert_true(id.begins_with(SEGMENT_PREFIX), "segment id %s starts with l3_" % id)
		assert_false(seen.has(id), "segment id %s is unique" % id)
		seen.append(id)
	assert_eq(seen.size(), _segments().size(), "every segment has a distinct id")
