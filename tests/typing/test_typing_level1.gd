extends GutTest
## TYP-L1 contract tests: the typing segments authored for level 1 (Neon Reef).
## These are pure data tests: they load the stage, the segment .tres files and
## the two bosses, then check the shape of the authored content.

const STAGE_PATH := "res://data/stages/stage_1.tres"
const BANK_PATH := "res://data/typing/words/neon_reef.tres"
const MID_BOSS_PATH := "res://data/bosses/gatekeeper.tres"
const END_BOSS_PATH := "res://data/bosses/core_warden.tres"


func _stage() -> StageDef:
	var stage := load(STAGE_PATH) as StageDef
	assert_not_null(stage, "stage_1 loads as a StageDef")
	return stage


func _bank() -> WordBankDef:
	var bank := load(BANK_PATH) as WordBankDef
	assert_not_null(bank, "the neon_reef word bank loads")
	return bank


func _segments_with_trigger(segments: Array[TypingSegmentDef], trigger: TypingSegmentDef.Trigger) -> Array[TypingSegmentDef]:
	var out: Array[TypingSegmentDef] = []
	for segment in segments:
		if segment != null and segment.trigger == trigger:
			out.append(segment)
	return out


func _boss_patterns(boss: BossDef) -> Array[PatternDef]:
	var out: Array[PatternDef] = []
	assert_not_null(boss, "the boss loads")
	if boss == null:
		return out
	for phase in boss.phases:
		if phase == null:
			continue
		for pattern in phase.patterns:
			if pattern != null:
				out.append(pattern)
	return out


func _uses_pattern(patterns: Array[PatternDef], pattern: PatternDef) -> bool:
	if pattern == null:
		return false
	for used in patterns:
		if used.resource_path == pattern.resource_path:
			return true
	return false


## Returns "" when the phrase is plain ASCII letters and single spaces with one
## trailing period, and its word count and length fall inside the given bounds.
func _phrase_problem(
	phrase: String, min_words: int, max_words: int, min_chars: int, max_chars: int
) -> String:
	var length := phrase.length()
	if length < min_chars or length > max_chars:
		return "phrase length %d is outside %d..%d: %s" % [length, min_chars, max_chars, phrase]
	if not phrase.ends_with("."):
		return "phrase needs one trailing period: " + phrase
	if phrase.begins_with(" ") or phrase.contains("  "):
		return "phrase has leading or repeated spaces: " + phrase
	var words := phrase.trim_suffix(".").split(" ", false)
	if words.size() < min_words or words.size() > max_words:
		return "phrase has %d words, outside %d..%d: %s" % [words.size(), min_words, max_words, phrase]
	for i in length:
		var code := phrase.unicode_at(i)
		if i == length - 1:
			if code != 46:
				return "phrase does not end with a period: " + phrase
		elif code == 46:
			return "only the final character may be a period: " + phrase
		elif code == 32:
			continue
		elif (code >= 65 and code <= 90) or (code >= 97 and code <= 122):
			continue
		else:
			return "phrase has a non-ASCII character: " + phrase
	return ""


func test_stage_has_typing_segments() -> void:
	var stage := _stage()
	assert_not_null(stage)
	assert_false(stage.typing_segments.is_empty(), "stage_1 carries typing segments")
	assert_gte(stage.typing_segments.size(), 3, "level 1 has the time, mid-boss and end-boss segments")
	for segment in stage.typing_segments:
		assert_not_null(segment, "every listed typing segment loads")


func test_all_segments_validate_clean() -> void:
	var stage := _stage()
	assert_false(stage.typing_segments.is_empty(), "there is something to validate")
	for segment in stage.typing_segments:
		assert_eq(segment.validate(), PackedStringArray(), "segment %s validates" % segment.id)


func test_time_segments_use_level_bank_and_approach() -> void:
	var bank := _bank()
	var time_segments := _segments_with_trigger(_stage().typing_segments, TypingSegmentDef.Trigger.TIME)
	assert_gt(time_segments.size(), 0, "level 1 has a TIME segment")
	for segment in time_segments:
		assert_eq(segment.approach, TypingSegmentDef.Approach.LANES, "TIME segments use LANES")
		assert_not_null(segment.word_bank, "the TIME segment has a word bank")
		if segment.word_bank != null:
			assert_eq(segment.word_bank.resource_path, bank.resource_path, "TIME segments use the level bank")
		assert_gt(segment.duration, 0.0, "the TIME segment has a duration")
		assert_true(segment.max_live_words >= TypingSegmentDef.MIN_LIVE_WORDS, "live word cap is in range")
		assert_true(segment.max_live_words <= TypingSegmentDef.MAX_LIVE_WORDS, "live word cap is in range")


func test_time_segment_roster_enemies_appear_in_stage_waves() -> void:
	var stage := _stage()
	var wave_enemies: Dictionary = {}
	for wave in stage.waves:
		if wave != null and wave.enemy != null:
			wave_enemies[wave.enemy.resource_path] = true
	var time_segments := _segments_with_trigger(stage.typing_segments, TypingSegmentDef.Trigger.TIME)
	assert_gt(time_segments.size(), 0, "level 1 has a TIME segment")
	for segment in time_segments:
		assert_false(segment.roster.is_empty(), "the TIME segment has a roster")
		for enemy in segment.roster:
			assert_not_null(enemy, "a roster enemy loads")
			if enemy != null:
				assert_true(
					wave_enemies.has(enemy.resource_path),
					"roster enemy %s also spawns in the stage waves" % enemy.id
				)


func test_time_segments_fit_before_the_mid_boss() -> void:
	var stage := _stage()
	var time_segments := _segments_with_trigger(stage.typing_segments, TypingSegmentDef.Trigger.TIME)
	assert_gt(time_segments.size(), 0, "level 1 has a TIME segment")
	for segment in time_segments:
		assert_true(segment.at_time >= 5.0, "TIME segment %s starts at 5s or later" % segment.id)
		var end_time := segment.at_time + segment.duration
		assert_true(
			end_time <= stage.duration - 15.0,
			"TIME segment %s ends with 15s of stage left" % segment.id
		)
	var first: TypingSegmentDef = time_segments[0]
	assert_true(
		first.at_time + first.duration < stage.mid_boss_time,
		"the first TIME segment finishes before the mid boss"
	)


func test_mid_boss_phase_is_valid() -> void:
	var stage := _stage()
	var segments := _segments_with_trigger(stage.typing_segments, TypingSegmentDef.Trigger.MID_BOSS_PHASE)
	assert_eq(segments.size(), 1, "level 1 has one mid-boss segment")
	if segments.is_empty():
		return
	var segment: TypingSegmentDef = segments[0]
	var boss := load(MID_BOSS_PATH) as BossDef
	assert_not_null(boss, "the Gatekeeper loads")
	if boss == null:
		return
	var middle := boss.phases.size() / 2
	assert_eq(segment.phase_index, middle, "the segment opens the middle Gatekeeper phase")
	assert_true(segment.phase_index >= 0 and segment.phase_index < boss.phases.size(), "phase index is in range")
	assert_not_null(segment.phase, "the mid-boss segment carries a phase")
	if segment.phase == null:
		return
	assert_eq(segment.phase.mechanic, TypingPhaseDef.Mechanic.PASSCODE, "Gatekeeper uses PASSCODE")
	assert_eq(segment.phase.phrases.size(), 4, "PASSCODE has four phrases")
	for phrase in segment.phase.phrases:
		assert_eq(_phrase_problem(phrase, 3, 5, 18, 40), "", "mid-boss phrase is valid: " + phrase)
	assert_almost_eq(segment.phase.damage_per_word, 0.12, 0.0001)
	assert_almost_eq(segment.phase.phrase_time, 18.0, 0.0001)
	assert_eq(segment.phase.words_per_phase, 3)
	assert_not_null(segment.phase.fail_pattern, "the fail pattern is set")
	assert_true(_uses_pattern(_boss_patterns(boss), segment.phase.fail_pattern), "the fail pattern belongs to the Gatekeeper")
	assert_almost_eq(segment.duration, 24.0, 0.0001)
	assert_eq(segment.approach, TypingSegmentDef.Approach.LANES)
	assert_eq(segment.max_live_words, 3)
	assert_eq(segment.word_bank.resource_path, BANK_PATH)


func test_end_boss_phase_is_valid() -> void:
	var stage := _stage()
	var segments := _segments_with_trigger(stage.typing_segments, TypingSegmentDef.Trigger.BOSS_PHASE)
	assert_eq(segments.size(), 1, "level 1 has one end-boss segment")
	if segments.is_empty():
		return
	var segment: TypingSegmentDef = segments[0]
	var boss := load(END_BOSS_PATH) as BossDef
	assert_not_null(boss, "the Core Warden loads")
	if boss == null:
		return
	assert_eq(segment.phase_index, boss.phases.size() - 1, "the segment opens the last Core Warden phase")
	assert_true(segment.phase_index >= 0 and segment.phase_index < boss.phases.size(), "phase index is in range")
	assert_not_null(segment.phase, "the end-boss segment carries a phase")
	if segment.phase == null:
		return
	assert_eq(segment.phase.mechanic, TypingPhaseDef.Mechanic.OVERRIDE_RING, "Core Warden uses OVERRIDE_RING")
	assert_eq(segment.phase.phrases.size(), 5, "OVERRIDE_RING has five phrases")
	for phrase in segment.phase.phrases:
		assert_eq(_phrase_problem(phrase, 3, 6, 22, 48), "", "end-boss phrase is valid: " + phrase)
	assert_almost_eq(segment.phase.damage_per_word, 0.10, 0.0001)
	assert_almost_eq(segment.phase.phrase_time, 22.0, 0.0001)
	assert_eq(segment.phase.words_per_phase, 4)
	assert_not_null(segment.phase.fail_pattern, "the fail pattern is set")
	assert_true(_uses_pattern(_boss_patterns(boss), segment.phase.fail_pattern), "the fail pattern belongs to the Core Warden")
	assert_almost_eq(segment.duration, 30.0, 0.0001)
	assert_eq(segment.approach, TypingSegmentDef.Approach.LANES)
	assert_eq(segment.max_live_words, 4)
	assert_eq(segment.word_bank.resource_path, BANK_PATH)


func test_segment_ids_unique_and_prefixed() -> void:
	var stage := _stage()
	assert_false(stage.typing_segments.is_empty(), "there are segment ids to check")
	var seen: Dictionary = {}
	for segment in stage.typing_segments:
		assert_not_null(segment)
		if segment == null:
			continue
		var id := String(segment.id)
		assert_true(id.begins_with("l1_"), "segment id %s is prefixed l1_" % id)
		assert_false(seen.has(id), "segment id %s is unique" % id)
		seen[id] = true
