extends GutTest
## TYP-W7 contract tests: the arctic station and space elevator word banks are
## data-only resources that meet the same themed-bank minimums as the shipped
## banks, and their phrases stay distinct from every other bank.


const ARCTIC_PATH := "res://data/typing/words/arctic_station.tres"
const ELEVATOR_PATH := "res://data/typing/words/space_elevator.tres"
const EXTRA_PATHS: Array[String] = [ARCTIC_PATH, ELEVATOR_PATH]
const EXTRA_IDS: Array[StringName] = [&"arctic_station", &"space_elevator"]
const WORDS_DIR := "res://data/typing/words"
const MIN_WORDS := 140
const MIN_BAND_WORDS := 20
const MIN_FIRST_LETTERS := 18
const MIN_PHRASES := 30
const BAND_MINS: Array[int] = [3, 4, 6, 8]
const BAND_MAXS: Array[int] = [5, 6, 9, 12]
const PHRASE_MIN_WORDS := 2
const PHRASE_MAX_WORDS := 8


func test_extra_banks_load_with_ids() -> void:
	var banks := _load_extra()
	assert_eq(banks.size(), EXTRA_IDS.size(), "every extra bank loads")
	var by_id := {}
	for bank in banks:
		assert_not_null(bank, "extra bank is a WordBankDef resource")
		if bank == null:
			continue
		assert_false(bank.theme.is_empty(), "%s has a theme" % bank.id)
		assert_false(by_id.has(bank.id), "extra bank id %s is unique" % bank.id)
		by_id[bank.id] = true
	for id in EXTRA_IDS:
		assert_true(by_id.has(id), "extra bank %s exists" % id)


func test_extra_banks_meet_the_themed_bank_minimums() -> void:
	for bank in _load_extra():
		if bank == null:
			continue
		assert_gte(bank.words.size(), MIN_WORDS, "%s has at least %d words" % [bank.id, MIN_WORDS])
		assert_gte(_first_letters(bank).size(), MIN_FIRST_LETTERS,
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
		var seen_phrases := {}
		for phrase in bank.phrases:
			assert_false(phrase.strip_edges().is_empty(), "%s has no blank phrases" % bank.id)
			assert_between(_phrase_word_count(phrase), PHRASE_MIN_WORDS, PHRASE_MAX_WORDS,
				"%s phrase has two to eight words: %s" % [bank.id, phrase])
			assert_false(seen_phrases.has(phrase), "%s phrase is unique: %s" % [bank.id, phrase])
			seen_phrases[phrase] = true


func test_extra_banks_words_are_lowercase_ascii_and_unique() -> void:
	for bank in _load_extra():
		if bank == null:
			continue
		var seen := {}
		for word in bank.words:
			assert_true(_is_lowercase_ascii(word), "%s word %s is lowercase a-z" % [bank.id, word])
			assert_false(seen.has(word), "%s word %s is unique" % [bank.id, word])
			seen[word] = true


func test_extra_banks_share_no_phrase_with_other_banks() -> void:
	var all_paths := _all_bank_paths()
	assert_gte(all_paths.size(), EXTRA_PATHS.size(), "the words folder lists the extra banks")
	for bank in _load_extra():
		if bank == null:
			continue
		for path in all_paths:
			if path == bank.resource_path:
				continue
			var other := _load_bank(path)
			if other == null:
				continue
			for phrase in bank.phrases:
				assert_false(other.phrases.has(phrase),
					"%s phrase %s is not shared with %s" % [bank.id, phrase, other.id])


func _load_extra() -> Array[WordBankDef]:
	var out: Array[WordBankDef] = []
	for path in EXTRA_PATHS:
		var bank := _load_bank(path)
		if bank != null:
			out.append(bank)
	return out


func _load_bank(path: String) -> WordBankDef:
	var res: Resource = load(path)
	assert_true(res is WordBankDef, "%s holds a WordBankDef" % path)
	return res as WordBankDef


func _all_bank_paths() -> PackedStringArray:
	var paths := PackedStringArray()
	var dir := DirAccess.open(WORDS_DIR)
	if dir == null:
		return paths
	for file in dir.get_files():
		if file.ends_with(".tres"):
			paths.append(WORDS_DIR + "/" + file)
	paths.sort()
	return paths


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
