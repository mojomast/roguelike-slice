extends GutTest
## TYP-W4 contract tests: the two extra themed word and phrase banks are
## self-written data under data/typing/words and meet the same minimums as the
## other themed banks. They are not yet referenced by any typing segment.

const BANK_PATHS: Array[String] = [
	"res://data/typing/words/retro_computing.tres",
	"res://data/typing/words/garden_party.tres",
]
const BANK_IDS: Array[StringName] = [&"retro_computing", &"garden_party"]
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
	var banks := _load_extra_banks()
	assert_eq(banks.size(), BANK_PATHS.size(), "both extra banks load")
	var seen := {}
	for i in banks.size():
		var bank: WordBankDef = banks[i]
		assert_not_null(bank, "%s holds a WordBankDef" % BANK_PATHS[i])
		if bank == null:
			continue
		assert_eq(bank.id, BANK_IDS[i], "%s has id %s" % [BANK_PATHS[i], BANK_IDS[i]])
		assert_false(bank.theme.is_empty(), "%s has a theme" % bank.id)
		assert_false(seen.has(bank.id), "extra bank id %s is unique" % bank.id)
		seen[bank.id] = true
	for id in BANK_IDS:
		assert_true(seen.has(id), "extra bank %s exists" % id)


func test_extra_banks_meet_themed_bank_minimums() -> void:
	for bank in _load_extra_banks():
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
			for word in band:
				assert_between(word.length(), min_len, max_len,
					"%s only returns in-band words" % bank.id)
		assert_gte(bank.phrases.size(), MIN_PHRASES,
			"%s has at least %d phrases" % [bank.id, MIN_PHRASES])
		var seen := {}
		for phrase in bank.phrases:
			assert_false(phrase.strip_edges().is_empty(), "%s has no blank phrases" % bank.id)
			assert_between(_phrase_word_count(phrase), MIN_PHRASE_WORDS, MAX_PHRASE_WORDS,
				"%s phrase has two to eight words: %s" % [bank.id, phrase])
			assert_false(seen.has(phrase), "%s phrase is unique: %s" % [bank.id, phrase])
			seen[phrase] = true


func test_extra_banks_words_are_lowercase_ascii_and_unique() -> void:
	for bank in _load_extra_banks():
		if bank == null:
			continue
		var seen := {}
		for word in bank.words:
			assert_true(_is_lowercase_ascii(word), "%s word %s is lowercase a-z" % [bank.id, word])
			assert_false(seen.has(word), "%s word %s is unique" % [bank.id, word])
			seen[word] = true
		assert_eq(bank.ability_words.size(), 0, "%s ships no ability words" % bank.id)


func test_extra_banks_share_no_phrase_with_other_banks() -> void:
	var other_phrases := {}
	for path in OTHER_BANK_PATHS:
		var bank := _load_bank(path)
		if bank == null:
			continue
		for phrase in bank.phrases:
			other_phrases[phrase] = true
	var extra_phrases := {}
	for bank in _load_extra_banks():
		if bank == null:
			continue
		for phrase in bank.phrases:
			assert_false(other_phrases.has(phrase),
				"%s phrase is not used by another bank: %s" % [bank.id, phrase])
			assert_false(extra_phrases.has(phrase),
				"%s phrase is not shared with the other extra bank: %s" % [bank.id, phrase])
			extra_phrases[phrase] = true


func _load_extra_banks() -> Array[WordBankDef]:
	var out: Array[WordBankDef] = []
	for path in BANK_PATHS:
		var bank := _load_bank(path)
		if bank != null:
			out.append(bank)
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
