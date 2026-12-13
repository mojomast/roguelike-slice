extends GutTest
## TYP-6 contract tests: the typing segment and phase data model. These are
## pure data tests: no nodes, no input, no rendering.

const BANK_PATH := "res://data/typing/words/neon_reef.tres"
const ENEMY_PATH := "res://data/enemies/dart.tres"
const PATTERN_PATH := "res://data/patterns/boss_ring.tres"
const ROUNDTRIP_PATH := "user://typ6_segment_roundtrip.tres"
const APPROACH_COUNT := 5
const MECHANIC_COUNT := 11


func after_each() -> void:
	if FileAccess.file_exists(ROUNDTRIP_PATH):
		DirAccess.remove_absolute(ROUNDTRIP_PATH)


func _bank() -> WordBankDef:
	var bank := load(BANK_PATH) as WordBankDef
	assert_not_null(bank, "neon_reef bank loads")
	return bank


func _enemy() -> EnemyDef:
	var enemy := load(ENEMY_PATH) as EnemyDef
	assert_not_null(enemy, "dart enemy loads")
	return enemy


## A minimal TIME-triggered segment that should validate cleanly.
func _good_segment() -> TypingSegmentDef:
	var seg := TypingSegmentDef.new()
	seg.id = &"test_reef"
	seg.trigger = TypingSegmentDef.Trigger.TIME
	seg.at_time = 5.0
	seg.duration = 18.0
	seg.approach = TypingSegmentDef.Approach.LATTICE
	seg.word_bank = _bank()
	seg.roster = [_enemy()] as Array[EnemyDef]
	seg.max_live_words = 4
	seg.glyph_shot_rate = 1.5
	return seg


func test_segment_defaults() -> void:
	var seg := TypingSegmentDef.new()
	assert_eq(seg.id, &"", "id defaults empty")
	assert_eq(seg.trigger, TypingSegmentDef.Trigger.TIME, "trigger defaults TIME")
	assert_eq(seg.at_time, 0.0, "at_time defaults 0")
	assert_eq(seg.phase_index, 0, "phase_index defaults 0")
	assert_eq(seg.duration, 18.0, "duration defaults 18")
	assert_eq(seg.approach, TypingSegmentDef.Approach.LANES, "approach defaults LANES")
	assert_null(seg.word_bank, "word_bank defaults null")
	assert_eq(seg.roster.size(), 0, "roster defaults empty")
	assert_eq(seg.max_live_words, 6, "max_live_words defaults 6")
	assert_eq(seg.glyph_shot_rate, 1.0, "glyph_shot_rate defaults 1.0")
	assert_null(seg.phase, "phase defaults null")

	var phase := TypingPhaseDef.new()
	assert_eq(phase.mechanic, TypingPhaseDef.Mechanic.NONE, "mechanic defaults NONE")
	assert_eq(phase.phrases.size(), 0, "phrases default empty")
	assert_eq(phase.damage_per_word, 0.1, "damage_per_word defaults 0.1")
	assert_eq(phase.phrase_time, 20.0, "phrase_time defaults 20")
	assert_null(phase.fail_pattern, "fail_pattern defaults null")
	assert_eq(phase.words_per_phase, 3, "words_per_phase defaults 3")


func test_stage_def_has_empty_typing_segments_by_default() -> void:
	var stage := StageDef.new()
	assert_not_null(stage.typing_segments, "typing_segments is set")
	assert_eq(stage.typing_segments.size(), 0, "a fresh stage has no typing segments")


func test_validate_accepts_a_good_stage_segment() -> void:
	var seg := _good_segment()
	assert_eq(seg.validate(), PackedStringArray(), "a TIME segment with bank and roster validates")


func test_validate_rejects_missing_bank_and_roster() -> void:
	var seg := _good_segment()
	seg.word_bank = null
	seg.roster = [] as Array[EnemyDef]
	var problems := seg.validate()
	assert_gt(problems.size(), 0, "missing bank and roster are problems")
	var joined := " | ".join(problems)
	assert_string_contains(joined, "word_bank", "problem names the missing bank")
	assert_string_contains(joined, "roster", "problem names the missing roster")


func test_validate_rejects_boss_trigger_without_phase() -> void:
	var seg := _good_segment()
	seg.trigger = TypingSegmentDef.Trigger.BOSS_PHASE
	seg.phase = null
	var problems := seg.validate()
	assert_gt(problems.size(), 0, "a boss trigger without a phase is a problem")
	assert_string_contains(" | ".join(problems), "phase", "problem names the missing phase")

	var timer_only := TypingPhaseDef.new()
	seg.phase = timer_only
	problems = seg.validate()
	assert_gt(problems.size(), 0, "a NONE mechanic phase is still a problem")
	assert_string_contains(
		" | ".join(problems), "mechanic", "problem names the NONE mechanic"
	)

	var mid := _good_segment()
	mid.trigger = TypingSegmentDef.Trigger.MID_BOSS_PHASE
	mid.roster = [] as Array[EnemyDef]
	mid.phase = timer_only
	assert_gt(mid.validate().size(), 0, "MID_BOSS_PHASE follows the same rule")

	mid.phase = TypingPhaseDef.new()
	mid.phase.mechanic = TypingPhaseDef.Mechanic.CIPHER
	assert_eq(mid.validate(), PackedStringArray(), "an empty roster is fine for a boss trigger")


func test_segment_resource_roundtrips_through_tres() -> void:
	var seg := _good_segment()
	seg.phase = TypingPhaseDef.new()
	seg.phase.mechanic = TypingPhaseDef.Mechanic.CIPHER
	seg.phase.phrases = PackedStringArray(["Hold the frequency.", "Dive where light bends."])
	seg.phase.damage_per_word = 0.25
	seg.phase.phrase_time = 12.5
	seg.phase.fail_pattern = load(PATTERN_PATH) as PatternDef
	seg.phase.words_per_phase = 5

	var err := ResourceSaver.save(seg, ROUNDTRIP_PATH)
	assert_eq(err, OK, "segment saves to a user:// .tres")
	var loaded := ResourceLoader.load(ROUNDTRIP_PATH, "", ResourceLoader.CACHE_MODE_IGNORE) as TypingSegmentDef
	assert_not_null(loaded, "saved segment reloads as a TypingSegmentDef")

	assert_eq(loaded.id, seg.id, "id roundtrips")
	assert_eq(loaded.trigger, seg.trigger, "trigger roundtrips")
	assert_eq(loaded.at_time, seg.at_time, "at_time roundtrips")
	assert_eq(loaded.phase_index, seg.phase_index, "phase_index roundtrips")
	assert_eq(loaded.duration, seg.duration, "duration roundtrips")
	assert_eq(loaded.approach, seg.approach, "approach roundtrips")
	assert_eq(loaded.max_live_words, seg.max_live_words, "max_live_words roundtrips")
	assert_eq(loaded.glyph_shot_rate, seg.glyph_shot_rate, "glyph_shot_rate roundtrips")
	assert_not_null(loaded.word_bank, "word_bank roundtrips")
	assert_eq(loaded.word_bank.id, &"neon_reef", "word_bank keeps its id")
	assert_eq(loaded.roster.size(), seg.roster.size(), "roster size roundtrips")
	assert_eq(loaded.roster[0].id, &"dart", "roster keeps its enemy")

	assert_not_null(loaded.phase, "phase roundtrips")
	assert_eq(loaded.phase.mechanic, TypingPhaseDef.Mechanic.CIPHER, "mechanic roundtrips")
	assert_eq(loaded.phase.phrases, seg.phase.phrases, "phrases roundtrip")
	assert_eq(loaded.phase.damage_per_word, 0.25, "damage_per_word roundtrips")
	assert_eq(loaded.phase.phrase_time, 12.5, "phrase_time roundtrips")
	assert_eq(loaded.phase.words_per_phase, 5, "words_per_phase roundtrips")
	assert_not_null(loaded.phase.fail_pattern, "fail_pattern roundtrips")
	assert_eq(loaded.phase.fail_pattern.id, seg.phase.fail_pattern.id, "fail_pattern keeps its id")

	DirAccess.remove_absolute(ROUNDTRIP_PATH)
	assert_false(FileAccess.file_exists(ROUNDTRIP_PATH), "temp .tres is deleted")


func test_approach_and_mechanic_enums_cover_the_design() -> void:
	var approaches := TypingSegmentDef.Approach.keys()
	assert_eq(approaches.size(), APPROACH_COUNT, "five approaches are defined")
	assert_eq(TypingSegmentDef.Approach.LANES, 0, "LANES is first")
	assert_eq(TypingSegmentDef.Approach.LATTICE, 1, "LATTICE is second")
	assert_eq(TypingSegmentDef.Approach.VEINS, 2, "VEINS is third")
	assert_eq(TypingSegmentDef.Approach.PANELS, 3, "PANELS is fourth")
	assert_eq(TypingSegmentDef.Approach.HEX, 4, "HEX is last")
	for approach_name in ["LANES", "LATTICE", "VEINS", "PANELS", "HEX"]:
		assert_true(approaches.has(approach_name), "%s is present" % approach_name)

	var mechanics := TypingPhaseDef.Mechanic.keys()
	assert_eq(mechanics.size(), MECHANIC_COUNT, "eleven mechanics are defined")
	assert_eq(TypingPhaseDef.Mechanic.NONE, 0, "NONE is first")
	assert_eq(TypingPhaseDef.Mechanic.CORE_CIPHER, 10, "CORE_CIPHER is last")
	for mechanic_name in [
		"NONE", "PASSCODE", "OVERRIDE_RING", "CIPHER", "BROADSIDE", "CLOT_BURST",
		"HEARTBEAT", "WIND_DOWN", "REDACTION", "PISTON", "CORE_CIPHER",
	]:
		assert_true(mechanics.has(mechanic_name), "%s is present" % mechanic_name)

	var triggers := TypingSegmentDef.Trigger.keys()
	assert_eq(triggers.size(), 3, "three triggers are defined")
	assert_eq(TypingSegmentDef.Trigger.TIME, 0, "TIME is first")
	assert_eq(TypingSegmentDef.Trigger.MID_BOSS_PHASE, 1, "MID_BOSS_PHASE is second")
	assert_eq(TypingSegmentDef.Trigger.BOSS_PHASE, 2, "BOSS_PHASE is last")
