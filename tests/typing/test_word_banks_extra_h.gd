extends GutTest
## TYP-W8 contract tests: the extra themed typing word banks are data-only
## resources under data/typing/words and meet the same content minimums as the
## shipped themed banks, without borrowing phrases from any other bank.


const EXTRA_BANK_PATHS: Array[String] = [
	"res://data/typing/words/desert_caravan.tres",
	"res://data/typing/words/jazz_club.tres",
]
const EXTRA_BANK_IDS: Array[StringName] = [
	&"desert_caravan",
	&"jazz_club",
]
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
	var expected_themes: Dictionary = {
		&"desert_caravan": "deep space",
		&"jazz_club": "haunted diner",
	}
	assert_eq(EXTRA_BANK_PATHS.size(), EXTRA_BANK_IDS.size(), "one path per extra bank id")
	var seen := {}
	for i in EXTRA_BANK_PATHS.size():
		var bank := _load_bank(EXTRA_BANK_PATHS[i])
		assert_not_null(bank, "%s holds a WordBankDef" % EXTRA_BANK_PATHS[i])
		if bank == null:
			continue
		assert_eq(bank.id, EXTRA_BANK_IDS[i], "%s names its bank %s" % [EXTRA_BANK_PATHS[i], EXTRA_BANK_IDS[i]])
		assert_false(bank.theme.is_empty(), "%s has a theme" % bank.id)
		assert_true(expected_themes.has(bank.id), "%s is one of the new extra banks" % bank.id)
		if expected_themes.has(bank.id):
			var expected_theme: String = expected_themes[bank.id]
			assert_eq(bank.theme, expected_theme, "%s keeps its theme" % bank.id)
		assert_false(seen.has(bank.id), "extra bank id %s is unique" % bank.id)
		seen[bank.id] = true
	for id in EXTRA_BANK_IDS:
		assert_true(seen.has(id), "extra bank %s exists" % id)


func test_extra_banks_meet_the_themed_bank_minimums() -> void:
	for path in EXTRA_BANK_PATHS:
		var bank := _load_bank(path)
		if bank == null:
			continue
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
		var seen_phrases := {}
		for phrase in bank.phrases:
			assert_false(phrase.strip_edges().is_empty(), "%s has no blank phrases" % bank.id)
			assert_between(_phrase_word_count(phrase), MIN_PHRASE_WORDS, MAX_PHRASE_WORDS,
				"%s phrase has two to eight words: %s" % [bank.id, phrase])
			assert_false(seen_phrases.has(phrase), "%s phrase is unique: %s" % [bank.id, phrase])
			seen_phrases[phrase] = true
		assert_eq(bank.ability_words.size(), 0, "%s ships no ability words" % bank.id)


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


func test_extra_banks_share_no_phrase_with_other_banks() -> void:
	var owners_by_phrase := {}
	for bank in _load_all_banks():
		for phrase in bank.phrases:
			if not owners_by_phrase.has(phrase):
				owners_by_phrase[phrase] = []
			owners_by_phrase[phrase].append(bank.id)
	for path in EXTRA_BANK_PATHS:
		var bank := _load_bank(path)
		if bank == null:
			continue
		for phrase in bank.phrases:
			var owners: Array = owners_by_phrase[phrase]
			for owner_any in owners:
				var owner: StringName = owner_any
				assert_eq(owner, bank.id,
					"%s phrase %s is not shared with %s" % [bank.id, phrase, owner])


func _load_all_banks() -> Array[WordBankDef]:
	var out: Array[WordBankDef] = []
	for file_name in DirAccess.get_files_at(WORDS_DIR):
		if not file_name.ends_with(".tres"):
			continue
		var bank := _load_bank(WORDS_DIR + "/" + file_name)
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
