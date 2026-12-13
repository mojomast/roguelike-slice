extends GutTest
## TYP-W2 contract tests: the deep_space and haunted_diner word banks are
## self-written, data-only resources that meet the same minimums as the other
## themed banks and share no phrase with any shipped bank.


const EXTRA_BANK_PATHS: Array[String] = [
	"res://data/typing/words/deep_space.tres",
	"res://data/typing/words/haunted_diner.tres",
]
const EXTRA_BANK_IDS: Array[StringName] = [
	&"deep_space",
	&"haunted_diner",
]
const OTHER_BANK_PATHS: Array[String] = [
	"res://data/typing/words/common.tres",
	"res://data/typing/words/neon_reef.tres",
	"res://data/typing/words/iron_lattice.tres",
	"res://data/typing/words/crimson_vein.tres",
	"res://data/typing/words/cel_shock.tres",
	"res://data/typing/words/hive_forge.tres",
	"res://data/typing/words/abilities.tres",
]
const MIN_THEMED_WORDS := 140
const MIN_BAND_WORDS := 20
const MIN_FIRST_LETTERS := 18
const MIN_PHRASES := 30
const BAND_MINS: Array[int] = [3, 4, 6, 8]
const BAND_MAXS: Array[int] = [5, 6, 9, 12]
const MIN_PHRASE_WORDS := 2
const MAX_PHRASE_WORDS := 8


func test_extra_banks_load_with_ids() -> void:
	var banks := _load_banks(EXTRA_BANK_PATHS)
	assert_eq(banks.size(), EXTRA_BANK_PATHS.size(), "every extra bank loads")
	for i in banks.size():
		var bank: WordBankDef = banks[i]
		assert_not_null(bank, "extra bank %d is a WordBankDef resource" % i)
		if bank == null:
			continue
		assert_eq(bank.id, EXTRA_BANK_IDS[i], "extra bank %d has the expected id" % i)
		assert_false(bank.theme.is_empty(), "extra bank %s has a theme" % bank.id)
		assert_false(bank.words.is_empty(), "extra bank %s ships words" % bank.id)
		assert_false(bank.phrases.is_empty(), "extra bank %s ships phrases" % bank.id)
		assert_eq(bank.ability_words.size(), 0, "extra bank %s ships no ability words" % bank.id)


func test_extra_banks_meet_the_themed_bank_minimums() -> void:
	for bank in _load_banks(EXTRA_BANK_PATHS):
		if bank == null:
			continue
		assert_gte(bank.words.size(), MIN_THEMED_WORDS,
			"%s has at least %d words" % [bank.id, MIN_THEMED_WORDS])
		var letters := _first_letters(bank)
		assert_gte(letters.size(), MIN_FIRST_LETTERS,
			"%s spreads words over at least %d first letters" % [bank.id, MIN_FIRST_LETTERS])
		for i in BAND_MINS.size():
			var min_len := BAND_MINS[i]
			var max_len := BAND_MAXS[i]
			var band := bank.words_in_band(min_len, max_len)
			assert_gte(band.size(), MIN_BAND_WORDS,
				"%s has %d words in the %d-%d band" % [bank.id, MIN_BAND_WORDS, min_len, max_len])
		assert_gte(bank.phrases.size(), MIN_PHRASES,
			"%s has at least %d phrases" % [bank.id, MIN_PHRASES])
		var seen := {}
		for phrase in bank.phrases:
			assert_false(phrase.strip_edges().is_empty(), "%s has no blank phrases" % bank.id)
			assert_between(_phrase_word_count(phrase), MIN_PHRASE_WORDS, MAX_PHRASE_WORDS,
				"%s phrase has %d to %d words: %s" % [bank.id, MIN_PHRASE_WORDS, MAX_PHRASE_WORDS, phrase])
			assert_false(seen.has(phrase), "%s phrase is unique: %s" % [bank.id, phrase])
			seen[phrase] = true


func test_extra_banks_words_are_lowercase_ascii_and_unique() -> void:
	for bank in _load_banks(EXTRA_BANK_PATHS):
		if bank == null:
			continue
		var seen := {}
		for word in bank.words:
			assert_true(_is_lowercase_ascii(word), "%s word %s is lowercase a-z" % [bank.id, word])
			assert_false(seen.has(word), "%s word %s is unique" % [bank.id, word])
			seen[word] = true


func test_extra_banks_share_no_phrase_with_other_banks() -> void:
	var extra_banks := _load_banks(EXTRA_BANK_PATHS)
	for i in extra_banks.size():
		var bank := extra_banks[i]
		if bank == null:
			continue
		var other_phrases := {}
		for other_bank in _load_banks(OTHER_BANK_PATHS):
			if other_bank == null:
				continue
			for phrase in other_bank.phrases:
				other_phrases[phrase] = true
		for j in extra_banks.size():
			if j == i:
				continue
			var sibling := extra_banks[j]
			if sibling == null:
				continue
			for phrase in sibling.phrases:
				other_phrases[phrase] = true
		for phrase in bank.phrases:
			assert_false(other_phrases.has(phrase),
				"%s phrase is not reused by another bank: %s" % [bank.id, phrase])


func _load_banks(paths: Array[String]) -> Array[WordBankDef]:
	var out: Array[WordBankDef] = []
	for path in paths:
		out.append(_load_bank(path))
	return out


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
