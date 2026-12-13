class_name TypingMechanicRules
extends RefCounted
## Pure rule table and math for typing-mode boss phases. A mechanic only names
## a row of modifiers; the later boss-phase runtime reads the dictionary this
## class returns. No nodes, no RNG, no globals.

## Bonus words are the short words spawned by mechanics such as CLOT_BURST.
const BONUS_WORD_MIN_LENGTH := 3
const BONUS_WORD_MAX_LENGTH := 4
## phrase_time_at never reports less than this many seconds.
const MIN_PHRASE_TIME := 1.0

## Every key a rules dictionary carries, and the neutral NONE values.
const _DEFAULTS := {
	"sequential": false,
	"simultaneous": 1,
	"speed_mult": 1.0,
	"bonus_words": 0,
	"timer_bonus": 0.0,
	"beat_amplitude": 0.0,
	"beat_period": 2.0,
	"redact": false,
	"passes": 1,
}

## Only the fields a mechanic changes are listed; the rest keep _DEFAULTS.
const _OVERRIDES := {
	TypingPhaseDef.Mechanic.PASSCODE: {
		"sequential": true,
	},
	TypingPhaseDef.Mechanic.OVERRIDE_RING: {
		"simultaneous": 4,
	},
	TypingPhaseDef.Mechanic.CIPHER: {
		"sequential": true,
		"speed_mult": 1.25,
	},
	TypingPhaseDef.Mechanic.BROADSIDE: {
		"simultaneous": 3,
	},
	TypingPhaseDef.Mechanic.CLOT_BURST: {
		"simultaneous": 2,
		"bonus_words": 2,
	},
	TypingPhaseDef.Mechanic.HEARTBEAT: {
		"beat_amplitude": 0.3,
		"beat_period": 2.0,
	},
	TypingPhaseDef.Mechanic.WIND_DOWN: {
		"timer_bonus": 2.0,
	},
	TypingPhaseDef.Mechanic.REDACTION: {
		"sequential": true,
		"redact": true,
	},
	TypingPhaseDef.Mechanic.PISTON: {
		"simultaneous": 2,
		"speed_mult": 1.5,
	},
	TypingPhaseDef.Mechanic.CORE_CIPHER: {
		"sequential": true,
		"passes": 2,
	},
}


## Returns a fresh rules dictionary for one Mechanic value.
static func rules_for(mechanic: int) -> Dictionary:
	var rules: Dictionary = _DEFAULTS.duplicate()
	var overrides: Dictionary = _OVERRIDES.get(mechanic, {}) as Dictionary
	rules.merge(overrides, true)
	return rules


## The current phrase timer at elapsed seconds, breathing with the mechanic's
## beat. Amplitude 0 reports base_time; the result never drops below 1 second.
static func phrase_time_at(rules: Dictionary, base_time: float, elapsed: float) -> float:
	var amplitude: float = float(rules.get("beat_amplitude", 0.0))
	var period: float = float(rules.get("beat_period", 2.0))
	if amplitude == 0.0 or period <= 0.0:
		return maxf(base_time, MIN_PHRASE_TIME)
	var wave: float = 1.0 + amplitude * sin(TAU * elapsed / period)
	return maxf(base_time * wave, MIN_PHRASE_TIME)


## Damage words required to clear the phase across every pass.
static func words_needed(rules: Dictionary, words_per_phase: int) -> int:
	return words_per_phase * int(rules.get("passes", 1))


## Splits a phrase on spaces and drops a trailing period from each token.
static func phrase_words(phrase: String) -> PackedStringArray:
	var out := PackedStringArray()
	for part: String in phrase.split(" ", false):
		var word: String = part.strip_edges()
		if word.ends_with("."):
			word = word.substr(0, word.length() - 1)
		if word.is_empty():
			continue
		out.append(word)
	return out


## The index-th bonus-length word in bank order, wrapping around. Returns ""
## when the bank holds no 3-4 letter word.
static func bonus_word_for(bank_words: PackedStringArray, index: int) -> String:
	var candidates := PackedStringArray()
	for word: String in bank_words:
		var length := word.length()
		if length >= BONUS_WORD_MIN_LENGTH and length <= BONUS_WORD_MAX_LENGTH:
			candidates.append(word)
	if candidates.is_empty():
		return ""
	return candidates[posmod(index, candidates.size())]
