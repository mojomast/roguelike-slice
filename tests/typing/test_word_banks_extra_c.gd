extends GutTest
## TYP-W3 contract tests: two extra self-written typing banks ship as data-only
## resources and meet the same wording, band, letter and phrase minimums as the
## other themed banks.

const BANK_PATHS: Array[String] = [
	"res://data/typing/words/pirate_radio.tres",
	"res://data/typing/words/mountain_rescue.tres",
]
const EXPECTED_IDS: Array[StringName] = [&"pirate_radio", &"mountain_rescue"]
const EXPECTED_THEMES: Array[String] = ["deep space", "haunted diner"]
const WORDS_DIR := "res://data/typing/words"
const MIN_WORDS := 140
const MIN_BAND_WORDS := 20
const MIN_FIRST_LETTERS := 18
const MIN_PHRASES := 30
const MIN_PHRASE_WORDS := 2
const MAX_PHRASE_WORDS := 8
const BAND_MINS: Array[int] = [3, 4, 6, 8]
const BAND_MAXS: Array[int] = [5, 6, 9, 12]


func test_extra_banks_load_with_ids() -> void:
	for i in BANK_PATHS.size():
		var bank := _load_bank(BANK_PATHS[i])
		assert_not_null(bank, "%s loads as a WordBankDef" % BANK_PATHS[i])
		if bank == null:
			continue
		assert_eq(bank.id, EXPECTED_IDS[i], "%s has id %s" % [BANK_PATHS[i], EXPECTED_IDS[i]])
		assert_eq(bank.theme, EXPECTED_THEMES[i], "%s names its theme" % bank.id)
		assert_eq(bank.ability_words.size(), 0, "%s ships no ability words" % bank.id)


func test_extra_banks_meet_themed_bank_minimums() -> void:
	for bank in _load_extra_banks():
		assert_gte(bank.words.size(), MIN_WORDS, "%s has at least %d words" % [bank.id, MIN_WORDS])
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
		for phrase in bank.phrases:
			assert_between(_phrase_word_count(phrase), MIN_PHRASE_WORDS, MAX_PHRASE_WORDS,
				"%s phrase has %d to %d words: %s" % [bank.id, MIN_PHRASE_WORDS, MAX_PHRASE_WORDS, phrase])


func test_extra_banks_words_are_lowercase_ascii_and_unique() -> void:
	for bank in _load_extra_banks():
		var seen := {}
		for word in bank.words:
			assert_true(_is_lowercase_ascii(word), "%s word %s is lowercase a-z" % [bank.id, word])
			assert_false(seen.has(word), "%s word %s is unique" % [bank.id, word])
			seen[word] = true
		var phrase_seen := {}
		for phrase in bank.phrases:
			assert_false(phrase.strip_edges().is_empty(), "%s has no blank phrases" % bank.id)
			var normalized := _normalized_phrase(phrase)
			assert_false(phrase_seen.has(normalized), "%s phrase is unique: %s" % [bank.id, phrase])
			phrase_seen[normalized] = true


func test_extra_banks_share_no_phrase_with_other_banks() -> void:
	for bank in _load_extra_banks():
		var other_phrases := _phrases_from_other_banks(bank.resource_path)
		for phrase in bank.phrases:
			assert_false(other_phrases.has(_normalized_phrase(phrase)),
				"%s phrase is not shared with another bank: %s" % [bank.id, phrase])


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


func _phrases_from_other_banks(own_path: String) -> Dictionary:
	var out := {}
	for file_name_any in DirAccess.get_files_at(WORDS_DIR):
		var file_name: String = file_name_any
		if not file_name.ends_with(".tres"):
			continue
		var path := "%s/%s" % [WORDS_DIR, file_name]
		if path == own_path:
			continue
		var res: Resource = load(path)
		if not (res is WordBankDef):
			continue
		var bank := res as WordBankDef
		for phrase in bank.phrases:
			out[_normalized_phrase(phrase)] = true
	return out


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


func _normalized_phrase(phrase: String) -> String:
	return phrase.strip_edges().to_lower()


func _phrase_word_count(phrase: String) -> int:
	return phrase.strip_edges().split(" ", false).size()
