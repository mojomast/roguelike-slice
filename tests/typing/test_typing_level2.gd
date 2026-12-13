extends GutTest
## TYP-L2: authored typing segments for level 2, Iron Lattice. These are pure
## data contract tests: load the stage, walk its segments and the bosses they
## name. No nodes, input or rendering.

const STAGE_PATH := "res://data/stages/stage_2.tres"
const BANK_PATH := "res://data/typing/words/iron_lattice.tres"
const MID_BOSS_PATH := "res://data/bosses/gatekeeper.tres"
const END_BOSS_PATH := "res://data/bosses/dreadnought.tres"
const ID_PREFIX := "l2_"

const MID_PHRASE_WORDS := Vector2i(3, 5)
const MID_PHRASE_CHARS := Vector2i(18, 40)
const END_PHRASE_WORDS := Vector2i(3, 6)
const END_PHRASE_CHARS := Vector2i(22, 48)


func _stage() -> StageDef:
	var stage := load(STAGE_PATH) as StageDef
	assert_not_null(stage, "stage 2 loads as a StageDef")
	return stage


func _segments() -> Array[TypingSegmentDef]:
	return _stage().typing_segments


func _by_trigger(trigger: int) -> Array[TypingSegmentDef]:
	var out: Array[TypingSegmentDef] = []
	for seg in _segments():
		if seg.trigger == trigger:
			out.append(seg)
	return out


func _is_letter_or_space(ch: String) -> bool:
	var code := ch.unicode_at(0)
	return (
		(code >= 65 and code <= 90)
		or (code >= 97 and code <= 122)
		or code == 32
	)


func _assert_phrase(phrase: String, words: Vector2i, chars: Vector2i) -> void:
	assert_true(phrase.ends_with("."), "%s ends with one period" % phrase)
	assert_false(phrase.ends_with(".."), "%s has no double period" % phrase)
	assert_between(phrase.length(), chars.x, chars.y, "%s length" % phrase)
	for i in phrase.length():
		var ch := phrase[i]
		if i == phrase.length() - 1:
			assert_eq(ch, ".", "%s ends with a period only" % phrase)
		else:
			assert_true(
				_is_letter_or_space(ch), "%s has ASCII letter or space at %d" % [phrase, i]
			)
	var body := phrase.substr(0, phrase.length() - 1)
	var word_count := body.split(" ", false).size()
	assert_between(word_count, words.x, words.y, "%s word count" % phrase)


func test_stage_has_typing_segments() -> void:
	var segments := _segments()
	assert_gte(segments.size(), 3, "stage 2 carries the authored typing segments")
	assert_gte(
		_by_trigger(TypingSegmentDef.Trigger.TIME).size(), 1, "there is a TIME segment"
	)
	assert_gte(
		_by_trigger(TypingSegmentDef.Trigger.MID_BOSS_PHASE).size(),
		1,
		"there is a mid-boss segment"
	)
	assert_gte(
		_by_trigger(TypingSegmentDef.Trigger.BOSS_PHASE).size(), 1, "there is a boss segment"
	)


func test_all_segments_validate_clean() -> void:
	for seg in _segments():
		assert_eq(
			seg.validate(), PackedStringArray(), "%s validates cleanly" % String(seg.id)
		)


func test_time_segments_use_level_bank_and_approach() -> void:
	var times := _by_trigger(TypingSegmentDef.Trigger.TIME)
	assert_gte(times.size(), 1, "at least one TIME segment exists")
	for seg in times:
		assert_not_null(seg.word_bank, "%s has a word bank" % String(seg.id))
		assert_eq(
			seg.word_bank.resource_path,
			BANK_PATH,
			"%s uses the Iron Lattice bank" % String(seg.id)
		)
		assert_eq(
			seg.approach,
			TypingSegmentDef.Approach.LATTICE,
			"%s uses the LATTICE approach" % String(seg.id)
		)
		assert_eq(seg.max_live_words, 4, "%s caps live words at 4" % String(seg.id))
		assert_almost_eq(
			seg.glyph_shot_rate, 1.0, 0.0001, "%s fires glyph shots at 1/s" % String(seg.id)
		)


func test_time_segment_roster_enemies_appear_in_stage_waves() -> void:
	var stage := _stage()
	var wave_enemies := {}
	for wave in stage.waves:
		if wave.enemy != null:
			wave_enemies[wave.enemy.id] = true

	var times := _by_trigger(TypingSegmentDef.Trigger.TIME)
	assert_gte(times.size(), 1, "at least one TIME segment exists")
	for seg in times:
		assert_eq(seg.roster.size(), 3, "%s rosters three enemies" % String(seg.id))
		for enemy in seg.roster:
			assert_not_null(enemy, "%s roster entry loads" % String(seg.id))
			assert_true(
				wave_enemies.has(enemy.id),
				"%s roster enemy %s appears in the stage waves"
				% [String(seg.id), String(enemy.id)]
			)


func test_time_segments_fit_before_the_mid_boss() -> void:
	var stage := _stage()
	var times := _by_trigger(TypingSegmentDef.Trigger.TIME)
	assert_gte(times.size(), 1, "at least one TIME segment exists")
	for seg in times:
		assert_gte(seg.at_time, 5.0, "%s starts at least 5s in" % String(seg.id))
		assert_lte(
			seg.at_time + seg.duration,
			stage.duration - 15.0,
			"%s ends 15s before the stage does" % String(seg.id)
		)
	var first: TypingSegmentDef = times[0]
	assert_lt(
		first.at_time + first.duration,
		stage.mid_boss_time,
		"the first TIME segment clears before the mid-boss"
	)


func test_mid_boss_phase_is_valid() -> void:
	var segments := _by_trigger(TypingSegmentDef.Trigger.MID_BOSS_PHASE)
	assert_eq(segments.size(), 1, "there is exactly one mid-boss segment")
	var seg: TypingSegmentDef = segments[0]
	var boss := load(MID_BOSS_PATH) as BossDef
	assert_not_null(boss, "Gatekeeper loads as a BossDef")
	assert_eq(seg.phase_index, boss.phases.size() / 2, "the phase index names the middle phase")
	assert_lt(seg.phase_index, boss.phases.size(), "the phase index is in range")
	assert_not_null(seg.phase, "the mid-boss segment has a phase")
	assert_eq(
		seg.phase.mechanic, TypingPhaseDef.Mechanic.CIPHER, "the mechanic is CIPHER"
	)
	assert_eq(seg.phase.phrases.size(), 4, "CIPHER carries four phrases")
	assert_eq(seg.phase.words_per_phase, 3, "CIPHER needs three words")
	assert_almost_eq(seg.phase.damage_per_word, 0.12, 0.0001, "damage per word is 0.12")
	assert_almost_eq(seg.phase.phrase_time, 18.0, 0.0001, "phrase time is 18s")
	assert_not_null(seg.phase.fail_pattern, "CIPHER names a fail pattern")
	for phrase in seg.phase.phrases:
		_assert_phrase(String(phrase), MID_PHRASE_WORDS, MID_PHRASE_CHARS)


func test_end_boss_phase_is_valid() -> void:
	var segments := _by_trigger(TypingSegmentDef.Trigger.BOSS_PHASE)
	assert_eq(segments.size(), 1, "there is exactly one boss segment")
	var seg: TypingSegmentDef = segments[0]
	var boss := load(END_BOSS_PATH) as BossDef
	assert_not_null(boss, "Dreadnought loads as a BossDef")
	assert_eq(
		seg.phase_index, boss.phases.size() - 1, "the phase index names the last phase"
	)
	assert_lt(seg.phase_index, boss.phases.size(), "the phase index is in range")
	assert_not_null(seg.phase, "the boss segment has a phase")
	assert_eq(
		seg.phase.mechanic, TypingPhaseDef.Mechanic.BROADSIDE, "the mechanic is BROADSIDE"
	)
	assert_eq(seg.phase.phrases.size(), 5, "BROADSIDE carries five phrases")
	assert_eq(seg.phase.words_per_phase, 4, "BROADSIDE needs four words")
	assert_almost_eq(seg.phase.damage_per_word, 0.1, 0.0001, "damage per word is 0.10")
	assert_almost_eq(seg.phase.phrase_time, 22.0, 0.0001, "phrase time is 22s")
	assert_not_null(seg.phase.fail_pattern, "BROADSIDE names a fail pattern")
	for phrase in seg.phase.phrases:
		_assert_phrase(String(phrase), END_PHRASE_WORDS, END_PHRASE_CHARS)


func test_segment_ids_unique_and_prefixed() -> void:
	var seen := {}
	for seg in _segments():
		var id := String(seg.id)
		assert_true(id.begins_with(ID_PREFIX), "%s starts with the l2_ prefix" % id)
		assert_false(seen.has(id), "%s is unique" % id)
		seen[id] = true
