extends GutTest
## TYP-W5 contract tests: the two extra themed word banks ship as data-only
## WordBankDef resources under data/typing/words and meet the same minimums as
## the shipped themed banks.


const OCEAN_PATH := "res://data/typing/words/ocean_floor.tres"
const THUNDER_PATH := "res://data/typing/words/thunderstorm.tres"
const WORDS_DIR := "res://data/typing/words"
const EXTRA_PATHS: Array[String] = [OCEAN_PATH, THUNDER_PATH]
const EXTRA_IDS: Array[StringName] = [&"ocean_floor", &"thunderstorm"]
const MIN_WORDS := 140
const MIN_BAND_WORDS := 20
const MIN_FIRST_LETTERS := 18
const MIN_PHRASES := 30
const BAND_MINS: Array[int] = [3, 4, 6, 8]
const BAND_MAXS: Array[int] = [5, 6, 9, 12]


func test_extra_banks_load_with_ids() -> void:
	for i in EXTRA_PATHS.size():
		var bank := _load_bank(EXTRA_PATHS[i])
		assert_not_null(bank, "%s loads as a WordBankDef" % EXTRA_PATHS[i])
		if bank == null:
			continue
		assert_eq(bank.id, EXTRA_IDS[i], "%s has id %s" % [EXTRA_PATHS[i], EXTRA_IDS[i]])
		assert_false(bank.theme.is_empty(), "%s has a theme" % bank.id)
		assert_eq(bank.ability_words.size(), 0, "%s ships no ability words" % bank.id)
	var seen := {}
	for bank in _load_extra_banks():
		assert_false(seen.has(bank.id), "extra bank id %s is unique" % bank.id)
		seen[bank.id] = true


func test_extra_banks_meet_the_themed_bank_minimums() -> void:
	for bank in _load_extra_banks():
		assert_gte(bank.words.size(), MIN_WORDS,
			"%s has at least %d words" % [bank.id, MIN_WORDS])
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
		var phrase_seen := {}
		for phrase in bank.phrases:
			assert_false(phrase.strip_edges().is_empty(), "%s has no blank phrases" % bank.id)
			assert_between(_phrase_word_count(phrase), 2, 8,
				"%s phrase has two to eight words: %s" % [bank.id, phrase])
			assert_false(phrase_seen.has(phrase), "%s phrase is unique: %s" % [bank.id, phrase])
			phrase_seen[phrase] = true


func test_extra_banks_words_are_lowercase_ascii_and_unique() -> void:
	for bank in _load_extra_banks():
		var seen := {}
		for word in bank.words:
			assert_true(_is_lowercase_ascii(word), "%s word %s is lowercase a-z" % [bank.id, word])
			assert_false(seen.has(word), "%s word %s is unique" % [bank.id, word])
			seen[word] = true


func test_extra_banks_share_no_phrase_with_other_banks() -> void:
	var other_banks := _load_other_banks()
	assert_gte(other_banks.size(), 1, "there are other banks to compare against")
	for bank in _load_extra_banks():
		var extra_phrases := _normalized_phrases(bank)
		for other in other_banks:
			if other.resource_path == bank.resource_path:
				continue
			for phrase in _normalized_phrases(other):
				assert_false(extra_phrases.has(phrase),
					"%s does not reuse a phrase from %s: %s" % [bank.id, other.id, phrase])


func _load_extra_banks() -> Array[WordBankDef]:
	var out: Array[WordBankDef] = []
	for path in EXTRA_PATHS:
		var bank := _load_bank(path)
		if bank != null:
			out.append(bank)
	return out


func _load_other_banks() -> Array[WordBankDef]:
	var out: Array[WordBankDef] = []
	var dir := DirAccess.open(WORDS_DIR)
	assert_not_null(dir, "%s is readable" % WORDS_DIR)
	if dir == null:
		return out
	for file_name in dir.get_files():
		if not file_name.ends_with(".tres"):
			continue
		var path := WORDS_DIR + "/" + file_name
		if EXTRA_PATHS.has(path):
			continue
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


func _normalized_phrases(bank: WordBankDef) -> Dictionary:
	var phrases := {}
	for phrase in bank.phrases:
		phrases[phrase.strip_edges().to_lower()] = true
	return phrases


func _phrase_word_count(phrase: String) -> int:
	return phrase.strip_edges().split(" ", false).size()
