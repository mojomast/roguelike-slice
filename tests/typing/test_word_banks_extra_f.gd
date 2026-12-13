extends GutTest
## TYP-W6 contract tests: the two extra self-written word and phrase banks ship
## as data-only WordBankDef resources under data/typing/words and meet the same
## minimums as the existing themed banks.

const EXTRA_BANK_PATHS: Array[String] = [
	"res://data/typing/words/night_market.tres",
	"res://data/typing/words/clock_tower.tres",
]
const EXTRA_IDS: Array[StringName] = [&"night_market", &"clock_tower"]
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


func test_extra_banks_load_with_ids() -> void:
	var by_id := {}
	for i in EXTRA_BANK_PATHS.size():
		var bank := _load_bank(EXTRA_BANK_PATHS[i])
		assert_not_null(bank, "%s holds a WordBankDef" % EXTRA_BANK_PATHS[i])
		if bank == null:
			continue
		assert_eq(bank.id, EXTRA_IDS[i], "%s names its expected id" % EXTRA_BANK_PATHS[i])
		assert_false(bank.theme.is_empty(), "%s has a theme" % bank.id)
		assert_false(by_id.has(bank.id), "extra bank id %s is unique" % bank.id)
		by_id[bank.id] = true
	for id in EXTRA_IDS:
		assert_true(by_id.has(id), "extra bank %s exists" % id)


func test_extra_banks_meet_the_themed_bank_minimums() -> void:
	for bank in _load_extras():
		assert_gte(bank.words.size(), MIN_THEMED_WORDS,
			"%s has at least %d words" % [bank.id, MIN_THEMED_WORDS])
		var letters := _first_letters(bank)
		assert_gte(letters.size(), MIN_FIRST_LETTERS,
			"%s spreads words over at least %d first letters" % [bank.id, MIN_FIRST_LETTERS])
		for i in BAND_MINS.size():
			var band := bank.words_in_band(BAND_MINS[i], BAND_MAXS[i])
			assert_gte(band.size(), MIN_BAND_WORDS,
				"%s has %d words in the %d-%d band"
				% [bank.id, MIN_BAND_WORDS, BAND_MINS[i], BAND_MAXS[i]])
		assert_gte(bank.phrases.size(), MIN_PHRASES,
			"%s has at least %d phrases" % [bank.id, MIN_PHRASES])
		for phrase in bank.phrases:
			assert_false(phrase.strip_edges().is_empty(), "%s has no blank phrases" % bank.id)
			assert_between(_phrase_word_count(phrase), 2, 8,
				"%s phrase has two to eight words: %s" % [bank.id, phrase])


func test_extra_banks_words_are_lowercase_ascii_and_unique() -> void:
	for bank in _load_extras():
		var seen := {}
		for word in bank.words:
			assert_true(_is_lowercase_ascii(word), "%s word %s is lowercase a-z" % [bank.id, word])
			assert_false(seen.has(word), "%s word %s is unique" % [bank.id, word])
			seen[word] = true


func test_extra_banks_share_no_phrase_with_other_banks() -> void:
	var others: Array[WordBankDef] = []
	for path in OTHER_BANK_PATHS:
		var other := _load_bank(path)
		if other != null:
			others.append(other)
	var extras := _load_extras()
	for bank in extras:
		for other in others:
			for phrase in bank.phrases:
				assert_false(other.phrases.has(phrase),
					"%s phrase is unique across banks: %s" % [bank.id, phrase])
	for i in extras.size():
		for j in range(i + 1, extras.size()):
			var a := extras[i]
			var b := extras[j]
			for phrase in a.phrases:
				assert_false(b.phrases.has(phrase),
					"%s and %s share no phrase: %s" % [a.id, b.id, phrase])


func _load_extras() -> Array[WordBankDef]:
	var out: Array[WordBankDef] = []
	for path in EXTRA_BANK_PATHS:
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
