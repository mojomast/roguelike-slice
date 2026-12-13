extends GutTest
## TYP-14A contract tests: TypingMechanicRules maps every boss mechanic to a
## complete modifier row, and TypingBossPhase is pure, deterministic phase
## state over those rules.

const RULE_KEYS: Array[String] = [
	"sequential",
	"simultaneous",
	"speed_mult",
	"bonus_words",
	"timer_bonus",
	"beat_amplitude",
	"beat_period",
	"redact",
	"passes",
]
const MECHANIC_COUNT := 11


func _phase(
	mechanic: int,
	phrases: PackedStringArray = PackedStringArray(["alpha beta"]),
	words_per_phase: int = 3,
	phrase_time: float = 20.0,
	damage_per_word: float = 0.1
) -> TypingPhaseDef:
	var phase := TypingPhaseDef.new()
	phase.mechanic = mechanic
	phase.phrases = phrases
	phase.words_per_phase = words_per_phase
	phase.phrase_time = phrase_time
	phase.damage_per_word = damage_per_word
	return phase


func test_all_mechanics_have_rules() -> void:
	var mechanics := TypingPhaseDef.Mechanic.values()
	assert_eq(mechanics.size(), MECHANIC_COUNT, "every shipped mechanic is covered")
	for mechanic: int in mechanics:
		var rules := TypingMechanicRules.rules_for(mechanic)
		assert_eq(rules.size(), RULE_KEYS.size(), "mechanic %d carries every rule key" % mechanic)
		for key: String in RULE_KEYS:
			assert_true(rules.has(key), "mechanic %d has key %s" % [mechanic, key])
		assert_eq(typeof(rules["sequential"]), TYPE_BOOL, "sequential is a bool")
		assert_eq(typeof(rules["simultaneous"]), TYPE_INT, "simultaneous is an int")
		assert_eq(typeof(rules["speed_mult"]), TYPE_FLOAT, "speed_mult is a float")
		assert_eq(typeof(rules["bonus_words"]), TYPE_INT, "bonus_words is an int")
		assert_eq(typeof(rules["timer_bonus"]), TYPE_FLOAT, "timer_bonus is a float")
		assert_eq(typeof(rules["beat_amplitude"]), TYPE_FLOAT, "beat_amplitude is a float")
		assert_eq(typeof(rules["beat_period"]), TYPE_FLOAT, "beat_period is a float")
		assert_eq(typeof(rules["redact"]), TYPE_BOOL, "redact is a bool")
		assert_eq(typeof(rules["passes"]), TYPE_INT, "passes is an int")


func test_none_is_neutral() -> void:
	var rules := TypingMechanicRules.rules_for(TypingPhaseDef.Mechanic.NONE)
	assert_false(bool(rules["sequential"]), "NONE is not sequential")
	assert_eq(int(rules["simultaneous"]), 1, "NONE shows one live word")
	assert_almost_eq(float(rules["speed_mult"]), 1.0, 0.0001, "NONE keeps normal speed")
	assert_eq(int(rules["bonus_words"]), 0, "NONE spawns no bonus words")
	assert_almost_eq(float(rules["timer_bonus"]), 0.0, 0.0001, "NONE adds no time")
	assert_almost_eq(float(rules["beat_amplitude"]), 0.0, 0.0001, "NONE does not breathe")
	assert_almost_eq(float(rules["beat_period"]), 2.0, 0.0001, "NONE keeps the default period")
	assert_false(bool(rules["redact"]), "NONE shows every letter")
	assert_eq(int(rules["passes"]), 1, "NONE clears one pass")


func test_sequential_mechanics() -> void:
	for mechanic: int in [
		TypingPhaseDef.Mechanic.PASSCODE,
		TypingPhaseDef.Mechanic.CIPHER,
		TypingPhaseDef.Mechanic.REDACTION,
		TypingPhaseDef.Mechanic.CORE_CIPHER,
	]:
		var rules := TypingMechanicRules.rules_for(mechanic)
		assert_true(bool(rules["sequential"]), "mechanic %d types words in order" % mechanic)
	assert_false(
		bool(TypingMechanicRules.rules_for(TypingPhaseDef.Mechanic.NONE)["sequential"]),
		"NONE stays unordered"
	)
	var cipher := TypingMechanicRules.rules_for(TypingPhaseDef.Mechanic.CIPHER)
	assert_almost_eq(float(cipher["speed_mult"]), 1.25, 0.0001, "CIPHER speeds the approach")
	var redaction := TypingMechanicRules.rules_for(TypingPhaseDef.Mechanic.REDACTION)
	assert_true(bool(redaction["redact"]), "REDACTION hides untyped letters")
	var core := TypingMechanicRules.rules_for(TypingPhaseDef.Mechanic.CORE_CIPHER)
	assert_eq(int(core["passes"]), 2, "CORE_CIPHER needs two passes")


func test_simultaneous_mechanics() -> void:
	var expected := {
		TypingPhaseDef.Mechanic.NONE: 1,
		TypingPhaseDef.Mechanic.OVERRIDE_RING: 4,
		TypingPhaseDef.Mechanic.BROADSIDE: 3,
		TypingPhaseDef.Mechanic.CLOT_BURST: 2,
		TypingPhaseDef.Mechanic.PISTON: 2,
	}
	for mechanic: int in expected:
		var rules := TypingMechanicRules.rules_for(mechanic)
		assert_eq(int(rules["simultaneous"]), int(expected[mechanic]),
			"mechanic %d shows the designed live-word count" % mechanic)
	var piston := TypingMechanicRules.rules_for(TypingPhaseDef.Mechanic.PISTON)
	assert_almost_eq(float(piston["speed_mult"]), 1.5, 0.0001, "PISTON pumps the approach")


func test_clot_burst_bonus_words() -> void:
	var rules := TypingMechanicRules.rules_for(TypingPhaseDef.Mechanic.CLOT_BURST)
	assert_eq(int(rules["simultaneous"]), 2, "CLOT_BURST shows two live words")
	assert_eq(int(rules["bonus_words"]), 2, "CLOT_BURST spawns two bonus words")
	var other := TypingMechanicRules.rules_for(TypingPhaseDef.Mechanic.BROADSIDE)
	assert_eq(int(other["bonus_words"]), 0, "other mechanics spawn no bonus words")


func test_heartbeat_timer_breathes_deterministically() -> void:
	var rules := TypingMechanicRules.rules_for(TypingPhaseDef.Mechanic.HEARTBEAT)
	assert_almost_eq(float(rules["beat_amplitude"]), 0.3, 0.0001, "HEARTBEAT amplitude is 0.3")
	assert_almost_eq(float(rules["beat_period"]), 2.0, 0.0001, "HEARTBEAT period is 2 seconds")
	assert_almost_eq(TypingMechanicRules.phrase_time_at(rules, 10.0, 0.0), 10.0, 0.0001,
		"the beat starts at the base time")
	assert_almost_eq(TypingMechanicRules.phrase_time_at(rules, 10.0, 0.5), 13.0, 0.0001,
		"the crest adds the amplitude")
	assert_almost_eq(TypingMechanicRules.phrase_time_at(rules, 10.0, 1.0), 10.0, 0.0001,
		"half a period crosses the base time")
	assert_almost_eq(TypingMechanicRules.phrase_time_at(rules, 10.0, 1.5), 7.0, 0.0001,
		"the trough subtracts the amplitude")
	assert_almost_eq(TypingMechanicRules.phrase_time_at(rules, 10.0, 2.0), 10.0, 0.0001,
		"a full period returns to the base time")
	assert_almost_eq(TypingMechanicRules.phrase_time_at(rules, 10.0, 4.5),
		TypingMechanicRules.phrase_time_at(rules, 10.0, 0.5), 0.0001,
		"the same phase of the beat repeats")
	assert_almost_eq(TypingMechanicRules.phrase_time_at(rules, 1.0, 1.5), 1.0, 0.0001,
		"a breathing timer never drops below one second")
	assert_almost_eq(TypingMechanicRules.phrase_time_at(rules, 8.0, 23.0),
		TypingMechanicRules.phrase_time_at(rules, 8.0, 23.0), 0.0001,
		"the same inputs give the same timer")


func test_wind_down_timer_bonus() -> void:
	var rules := TypingMechanicRules.rules_for(TypingPhaseDef.Mechanic.WIND_DOWN)
	assert_almost_eq(float(rules["timer_bonus"]), 2.0, 0.0001, "WIND_DOWN pays 2 seconds per word")
	var phase := _phase(TypingPhaseDef.Mechanic.WIND_DOWN, PackedStringArray(["slow down"]), 3, 20.0, 0.1)
	var boss := TypingBossPhase.new()
	boss.setup(phase)
	assert_almost_eq(boss.remaining_time(), 20.0, 0.0001, "the phrase starts on its base time")
	boss.word_done()
	assert_almost_eq(boss.remaining_time(), 22.0, 0.0001, "a finished word adds two seconds")
	boss.step(1.0)
	assert_almost_eq(boss.remaining_time(), 21.0, 0.0001, "the clock still runs after the bonus")
	boss.word_done()
	assert_almost_eq(boss.remaining_time(), 23.0, 0.0001, "every finished word adds two seconds")


func test_core_cipher_needs_two_passes() -> void:
	var rules := TypingMechanicRules.rules_for(TypingPhaseDef.Mechanic.CORE_CIPHER)
	assert_eq(TypingMechanicRules.words_needed(rules, 3), 6, "two passes need twice the words")
	var boss := TypingBossPhase.new()
	boss.setup(_phase(TypingPhaseDef.Mechanic.CORE_CIPHER, PackedStringArray(["core cipher"]), 3, 20.0, 0.1))
	for i in 3:
		boss.word_done()
	assert_false(boss.done(), "one pass does not clear CORE_CIPHER")
	assert_almost_eq(boss.damage_dealt(), 0.3, 0.0001, "three words deal three tenths")
	for i in 3:
		boss.word_done()
	assert_true(boss.done(), "the second pass clears CORE_CIPHER")
	assert_almost_eq(boss.damage_dealt(), 0.6, 0.0001, "six words deal six tenths")


func test_rules_for_returns_fresh_copies() -> void:
	var first := TypingMechanicRules.rules_for(TypingPhaseDef.Mechanic.PASSCODE)
	var second := TypingMechanicRules.rules_for(TypingPhaseDef.Mechanic.PASSCODE)
	assert_not_same(first, second, "each call returns a fresh dictionary")
	first["passes"] = 99
	first["sequential"] = false
	assert_eq(int(second["passes"]), 1, "mutating one copy leaves the other alone")
	assert_true(bool(second["sequential"]), "the other copy keeps its mechanic values")
	var neutral := TypingMechanicRules.rules_for(TypingPhaseDef.Mechanic.NONE)
	assert_eq(int(neutral["passes"]), 1, "the shared defaults were not mutated")
	assert_false(bool(neutral["sequential"]), "the shared defaults stay neutral")


func test_phrase_words_and_bonus_word_helpers() -> void:
	assert_eq(TypingMechanicRules.phrase_words("Hold the line."),
		PackedStringArray(["Hold", "the", "line"]), "a trailing period is stripped")
	assert_eq(TypingMechanicRules.phrase_words("Two  spaces"),
		PackedStringArray(["Two", "spaces"]), "extra spaces are skipped")
	assert_eq(TypingMechanicRules.phrase_words("Already clean"),
		PackedStringArray(["Already", "clean"]), "unpunctuated phrases split cleanly")
	assert_eq(TypingMechanicRules.phrase_words(""), PackedStringArray(),
		"an empty phrase has no words")
	var bank := PackedStringArray(["a", "cat", "dog", "wolf", "bird", "ox"])
	assert_eq(TypingMechanicRules.bonus_word_for(bank, 0), "cat", "index 0 picks the first 3-4 letter word")
	assert_eq(TypingMechanicRules.bonus_word_for(bank, 1), "dog", "index 1 picks the second candidate")
	assert_eq(TypingMechanicRules.bonus_word_for(bank, 2), "wolf", "index 2 picks the third candidate")
	assert_eq(TypingMechanicRules.bonus_word_for(bank, 3), "bird", "index 3 picks the fourth candidate")
	assert_eq(TypingMechanicRules.bonus_word_for(bank, 4), "cat", "the index wraps around")
	assert_eq(TypingMechanicRules.bonus_word_for(bank, -1), "bird", "a negative index wraps backwards")
	assert_eq(TypingMechanicRules.bonus_word_for(PackedStringArray(["a", "ox"]), 0), "",
		"a bank with no bonus-length word returns an empty string")


func test_boss_phase_timer_and_timeout() -> void:
	var phase := _phase(TypingPhaseDef.Mechanic.NONE, PackedStringArray(["alpha beta"]), 2, 5.0, 0.25)
	var boss := TypingBossPhase.new()
	boss.setup(phase)
	assert_almost_eq(boss.remaining_time(), 5.0, 0.0001, "the phrase starts with its full time")
	assert_false(boss.timed_out(), "a fresh phrase is not timed out")
	boss.step(2.0)
	assert_almost_eq(boss.remaining_time(), 3.0, 0.0001, "stepping spends the timer")
	assert_false(boss.timed_out(), "the phrase is still running")
	boss.step(1.5)
	assert_almost_eq(boss.remaining_time(), 1.5, 0.0001, "the timer keeps counting down")
	boss.step(2.0)
	assert_almost_eq(boss.remaining_time(), 0.0, 0.0001, "the timer stops at zero")
	assert_true(boss.timed_out(), "the phrase fails when the timer reaches zero")
	boss.step(5.0)
	assert_true(boss.timed_out(), "a timed-out phrase stays failed")
	boss.word_done()
	var progress := boss.damage_dealt()
	boss.restart_phrase()
	assert_false(boss.timed_out(), "restarting clears the fail")
	assert_almost_eq(boss.remaining_time(), 5.0, 0.0001, "restarting resets the timer")
	assert_almost_eq(boss.damage_dealt(), progress, 0.0001, "restarting keeps typed-word progress")


func test_boss_phase_damage_and_done() -> void:
	var phase := _phase(TypingPhaseDef.Mechanic.NONE, PackedStringArray(["hit it"]), 3, 10.0, 0.4)
	var boss := TypingBossPhase.new()
	boss.setup(phase)
	assert_almost_eq(boss.damage_dealt(), 0.0, 0.0001, "a fresh phase dealt no damage")
	assert_false(boss.done(), "a fresh phase is not done")
	boss.word_done()
	assert_almost_eq(boss.damage_dealt(), 0.4, 0.0001, "one word deals its fraction")
	boss.word_done()
	assert_false(boss.done(), "two of three words are not enough")
	boss.bonus_done()
	boss.bonus_done()
	assert_eq(boss.bonus_words_done(), 2, "bonus words are counted")
	assert_almost_eq(boss.damage_dealt(), 0.8, 0.0001, "bonus words deal no damage")
	assert_false(boss.done(), "bonus words do not clear the phase")
	boss.word_done()
	assert_true(boss.done(), "the third damage word clears the phase")
	assert_almost_eq(boss.damage_dealt(), 1.0, 0.0001, "damage is capped at 1.0")


func test_boss_phase_cycles_phrases() -> void:
	var phrases := PackedStringArray(["Alpha one", "Beta two", "Gamma three"])
	var phase := _phase(TypingPhaseDef.Mechanic.CORE_CIPHER, phrases, 2, 10.0, 0.1)
	var boss := TypingBossPhase.new()
	boss.setup(phase)
	assert_eq(boss.phrase_index(), 0, "the phase opens on its first phrase")
	assert_eq(boss.current_phrase(), "Alpha one", "the first phrase is current")
	boss.word_done()
	assert_eq(boss.phrase_index(), 1, "the next word advances the phrase")
	assert_eq(boss.current_phrase(), "Beta two", "the second phrase is current")
	boss.word_done()
	assert_false(boss.done(), "one pass of two words is not enough")
	assert_eq(boss.current_phrase(), "Gamma three", "the third phrase is current")
	boss.word_done()
	assert_eq(boss.phrase_index(), 0, "the phrase list wraps across passes")
	assert_eq(boss.current_phrase(), "Alpha one", "the first phrase returns")
	assert_false(boss.done(), "three words still leave the second pass open")
	boss.word_done()
	assert_true(boss.done(), "four words clear two passes of two")
	var empty := TypingBossPhase.new()
	empty.setup(_phase(TypingPhaseDef.Mechanic.NONE, PackedStringArray(), 1, 10.0, 0.1))
	assert_eq(empty.phrase_index(), 0, "a phase with no phrases reports index zero")
	assert_eq(empty.current_phrase(), "", "a phase with no phrases has no current text")
