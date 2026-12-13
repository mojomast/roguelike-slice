extends GutTest
## TYP-W1 contract tests: the arcade and kitchen chaos word banks are data-only
## resources under data/typing/words and obey the same minimums as the other
## themed banks.


const EXTRA_BANK_PATHS: Array[String] = [
	"res://data/typing/words/arcade.tres",
	"res://data/typing/words/kitchen_chaos.tres",
]
const EXTRA_IDS: Array[StringName] = [&"arcade", &"kitchen_chaos"]
const EXTRA_THEMES: Array[String] = ["arcade", "kitchen chaos"]
const OTHER_BANK_PATHS: Array[String] = [
	"res://data/typing/words/common.tres",
	"res://data/typing/words/neon_reef.tres",
	"res://data/typing/words/iron_lattice.tres",
	"res://data/typing/words/crimson_vein.tres",
	"res://data/typing/words/cel_shock.tres",
	"res://data/typing/words/hive_forge.tres",
	"res://data/typing/words/abilities.tres",
]
const MIN_WORDS := 140
const MIN_BAND_WORDS := 20
const MIN_FIRST_LETTERS := 18
const MIN_PHRASES := 30
const MIN_PHRASE_WORDS := 2
const MAX_PHRASE_WORDS := 8
const BAND_MINS: Array[int] = [3, 4, 6, 8]
const BAND_MAXS: Array[int] = [5, 6, 9, 12]


func test_extra_banks_load_with_ids() -> void:
	for i in EXTRA_BANK_PATHS.size():
		var bank := _load_bank(EXTRA_BANK_PATHS[i])
		if bank == null:
			continue
		assert_eq(bank.id, EXTRA_IDS[i], "%s has the expected id" % EXTRA_BANK_PATHS[i])
		assert_eq(bank.theme, EXTRA_THEMES[i], "%s has the expected theme" % bank.id)
		assert_eq(bank.ability_words.size(), 0, "%s ships no ability words" % bank.id)


func test_extra_banks_meet_the_themed_bank_minimums() -> void:
	for path in EXTRA_BANK_PATHS:
		var bank := _load_bank(path)
		if bank == null:
			continue
		assert_gte(bank.words.size(), MIN_WORDS,
			"%s has at least %d words" % [bank.id, MIN_WORDS])
		assert_gte(_first_letters(bank).size(), MIN_FIRST_LETTERS,
			"%s spreads words over at least %d first letters" % [bank.id, MIN_FIRST_LETTERS])
		for i in BAND_MINS.size():
			var band := bank.words_in_band(BAND_MINS[i], BAND_MAXS[i])
			assert_gte(band.size(), MIN_BAND_WORDS,
				"%s has %d words in the %d-%d band" % [
					bank.id, MIN_BAND_WORDS, BAND_MINS[i], BAND_MAXS[i]
				])
			for word in band:
				assert_between(word.length(), BAND_MINS[i], BAND_MAXS[i],
					"%s only returns in-band words" % bank.id)
		assert_gte(bank.phrases.size(), MIN_PHRASES,
			"%s has at least %d phrases" % [bank.id, MIN_PHRASES])
		for phrase in bank.phrases:
			assert_between(_phrase_word_count(phrase), MIN_PHRASE_WORDS, MAX_PHRASE_WORDS,
				"%s phrase has %d to %d words: %s" % [
					bank.id, MIN_PHRASE_WORDS, MAX_PHRASE_WORDS, phrase
				])


func test_extra_banks_words_are_lowercase_ascii_and_unique() -> void:
	for path in EXTRA_BANK_PATHS:
		var bank := _load_bank(path)
		if bank == null:
			continue
		var seen := {}
		for word in bank.words:
			assert_true(_is_lowercase_ascii(word), "%s word %s is lowercase a-z" % [bank.id, word])
			assert_false(seen.has(word), "%s word %s is unique" % [bank.id, word])
			seen[word] = true
		var ability_seen := {}
		for word in bank.ability_words:
			assert_true(_is_lowercase_ascii(word), "%s ability word %s is lowercase a-z" % [bank.id, word])
			assert_false(ability_seen.has(word), "%s ability word %s is unique" % [bank.id, word])
			ability_seen[word] = true


func test_extra_banks_share_no_phrase_with_other_banks() -> void:
	var other_phrases := {}
	for path in OTHER_BANK_PATHS:
		var bank := _load_bank(path)
		if bank == null:
			continue
		for phrase in bank.phrases:
			other_phrases[phrase] = bank.id
	for path in EXTRA_BANK_PATHS:
		var bank := _load_bank(path)
		if bank == null:
			continue
		for phrase in bank.phrases:
			assert_false(other_phrases.has(phrase),
				"%s phrase %s is not used by another bank" % [bank.id, phrase])


func _load_bank(path: String) -> WordBankDef:
	var res: Resource = load(path)
	assert_true(res is WordBankDef, "%s holds a WordBankDef" % path)
	return res as WordBankDef


func _is_lowercase_ascii(word: String) -> bool:
	if word.is_empty():
		return false
	for i in word.length():
		var code := word.unicode_at(i)
		if code < 97 or code > 122:
			return false
	return true


func _first_letters(bank: WordBankDef) -> Dictionary:
	var letters := {}
	for word in bank.words:
		letters[word.substr(0, 1)] = true
	return letters


func _phrase_word_count(phrase: String) -> int:
	return phrase.strip_edges().split(" ", false).size()
