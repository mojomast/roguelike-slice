extends GutTest
## TYP-2 contract tests: the typing-mode word and phrase banks are data-only
## resources under data/typing/words, and WordBankDef samples them deterministically.


const BANK_PATHS: Array[String] = [
	"res://data/typing/words/common.tres",
	"res://data/typing/words/neon_reef.tres",
	"res://data/typing/words/iron_lattice.tres",
	"res://data/typing/words/crimson_vein.tres",
	"res://data/typing/words/cel_shock.tres",
	"res://data/typing/words/hive_forge.tres",
	"res://data/typing/words/abilities.tres",
]
const THEMED_IDS: Array[StringName] = [
	&"common",
	&"neon_reef",
	&"iron_lattice",
	&"crimson_vein",
	&"cel_shock",
	&"hive_forge",
]
const ABILITIES_PATH := "res://data/typing/words/abilities.tres"
const COMMON_PATH := "res://data/typing/words/common.tres"
const NEON_PATH := "res://data/typing/words/neon_reef.tres"
const MIN_THEMED_WORDS := 140
const MIN_BAND_WORDS := 20
const MIN_FIRST_LETTERS := 18
const MIN_PHRASES := 30
const BAND_MINS: Array[int] = [3, 4, 6, 8]
const BAND_MAXS: Array[int] = [5, 6, 9, 12]
const ABILITY_COMMANDS: Array[String] = ["purge", "mend", "slow", "lance", "echo", "surge"]


func test_all_banks_load() -> void:
	var banks := _load_all()
	assert_eq(banks.size(), BANK_PATHS.size(), "every shipped bank loads")
	var by_id := {}
	for bank in banks:
		assert_not_null(bank, "bank is a WordBankDef resource")
		if bank == null:
			continue
		assert_ne(bank.id, &"", "%s has an id" % bank.resource_path)
		assert_false(bank.theme.is_empty(), "%s has a theme" % bank.id)
		assert_false(by_id.has(bank.id), "bank id %s is unique" % bank.id)
		by_id[bank.id] = true
	for id in THEMED_IDS:
		assert_true(by_id.has(id), "themed bank %s exists" % id)
	assert_true(by_id.has(&"abilities"), "the abilities bank exists")
	var abilities := _load_bank(ABILITIES_PATH)
	assert_eq(abilities.theme, "abilities", "the abilities bank names its theme")


func test_words_are_lowercase_ascii_and_unique() -> void:
	for bank in _load_all():
		if bank == null:
			continue
		if bank.id != &"abilities":
			assert_gte(bank.words.size(), MIN_THEMED_WORDS, "%s has enough words" % bank.id)
		var seen := {}
		for word in bank.words:
			assert_true(_is_lowercase_ascii(word), "%s word %s is lowercase a-z" % [bank.id, word])
			assert_false(seen.has(word), "%s word %s is unique" % [bank.id, word])
			seen[word] = true
		var abilities_seen := {}
		for word in bank.ability_words:
			assert_true(_is_lowercase_ascii(word), "%s ability word %s is lowercase a-z" % [bank.id, word])
			assert_false(abilities_seen.has(word), "%s ability word %s is unique" % [bank.id, word])
			abilities_seen[word] = true


func test_each_difficulty_band_has_enough_words() -> void:
	for bank in _load_all():
		if bank == null or bank.id == &"abilities":
			continue
		assert_gte(bank.words.size(), MIN_THEMED_WORDS, "%s has at least %d words" % [bank.id, MIN_THEMED_WORDS])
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


func test_phrases_have_two_to_eight_words() -> void:
	for bank in _load_all():
		if bank == null or bank.id == &"abilities":
			continue
		assert_gte(bank.phrases.size(), MIN_PHRASES, "%s has at least %d phrases" % [bank.id, MIN_PHRASES])
		var seen := {}
		for phrase in bank.phrases:
			assert_false(phrase.strip_edges().is_empty(), "%s has no blank phrases" % bank.id)
			assert_between(_phrase_word_count(phrase), 2, 8,
				"%s phrase has two to eight words: %s" % [bank.id, phrase])
			assert_false(seen.has(phrase), "%s phrase is unique: %s" % [bank.id, phrase])
			seen[phrase] = true


func test_pick_avoids_excluded_first_letters() -> void:
	var bank := _load_bank(COMMON_PATH)
	assert_not_null(bank, "the common bank loads")
	if bank == null:
		return
	var target := "s"
	var excluded := PackedStringArray()
	var all_excluded := PackedStringArray()
	for letter_any in _first_letters(bank).keys():
		var letter: String = letter_any
		all_excluded.append(letter)
		if letter != target:
			excluded.append(letter)
	for seed in range(1, 61):
		var rng := SeededRng.new(seed)
		var word := bank.pick(rng, 3, 12, excluded)
		assert_ne(word, "", "seed %d still finds a word" % seed)
		assert_true(word.begins_with(target), "seed %d picks a word starting with %s" % [seed, target])
		assert_between(word.length(), 3, 12, "seed %d keeps the length band" % seed)
	for seed in range(1, 21):
		var rng := SeededRng.new(seed)
		var word := bank.pick(rng, 3, 12, PackedStringArray(["S"]))
		assert_false(word.begins_with(target), "seed %d exclusion is case-insensitive" % seed)
	var none_rng := SeededRng.new(7)
	assert_eq(bank.pick(none_rng, 13, 20), "", "an empty band returns an empty word")
	var blocked_rng := SeededRng.new(7)
	assert_eq(bank.pick(blocked_rng, 3, 12, all_excluded), "",
		"excluding every first letter returns an empty word")


func test_pick_is_deterministic_for_a_seed() -> void:
	var word_rng_a := SeededRng.new(4242)
	var word_rng_b := SeededRng.new(4242)
	var phrase_rng_a := SeededRng.new(4242)
	var phrase_rng_b := SeededRng.new(4242)
	var bank := _load_bank(NEON_PATH)
	assert_not_null(bank, "the neon reef bank loads")
	if bank == null:
		return
	for i in 40:
		assert_eq(bank.pick(word_rng_a, 4, 8), bank.pick(word_rng_b, 4, 8),
			"word pick %d is identical for the same seed" % i)
		assert_eq(bank.pick_phrase(phrase_rng_a, 2, 8), bank.pick_phrase(phrase_rng_b, 2, 8),
			"phrase pick %d is identical for the same seed" % i)
	assert_eq(bank.pick(SeededRng.new(99), 3, 12), bank.pick(SeededRng.new(99), 3, 12),
		"a fresh RNG with the same seed repeats the first word")
	assert_eq(bank.pick_phrase(SeededRng.new(99), 2, 8), bank.pick_phrase(SeededRng.new(99), 2, 8),
		"a fresh RNG with the same seed repeats the first phrase")


func test_abilities_bank_has_command_words() -> void:
	var bank := _load_bank(ABILITIES_PATH)
	assert_not_null(bank, "the abilities bank loads")
	if bank == null:
		return
	assert_eq(bank.id, &"abilities", "the bank is the abilities bank")
	assert_eq(bank.words.size(), 0, "the abilities bank ships no plain words")
	assert_eq(bank.ability_words.size(), ABILITY_COMMANDS.size(),
		"the abilities bank has exactly the six command words")
	for i in ABILITY_COMMANDS.size():
		assert_eq(bank.ability_words[i], ABILITY_COMMANDS[i],
			"ability command %d is %s" % [i, ABILITY_COMMANDS[i]])
	var seen := {}
	for word in bank.ability_words:
		assert_true(_is_lowercase_ascii(word), "ability word %s is lowercase a-z" % word)
		assert_false(seen.has(word), "ability word %s is unique" % word)
		seen[word] = true


func _load_all() -> Array[WordBankDef]:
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
