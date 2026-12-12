class_name WordBankDef
extends Resource
## One typing-mode word and phrase bank. Lives as a .tres file under
## res://data/typing/words/. Words are plain lowercase a-z tokens; phrases keep
## their normal capitals and punctuation, and the engine normalises them for the
## lower typing difficulties.


@export var id: StringName
@export var theme: String
@export var words: PackedStringArray = PackedStringArray()
@export var phrases: PackedStringArray = PackedStringArray()
@export var ability_words: PackedStringArray = PackedStringArray()


## Every word whose length falls inside the inclusive [min_len, max_len] band,
## preserving bank order.
func words_in_band(min_len: int, max_len: int) -> PackedStringArray:
	var out := PackedStringArray()
	for word in words:
		var length := word.length()
		if length >= min_len and length <= max_len:
			out.append(word)
	return out


## Uniformly picks one word in the band whose first letter is not in
## exclude_first. Returns "" when nothing matches.
func pick(
	rng: SeededRng,
	min_len: int,
	max_len: int,
	exclude_first: PackedStringArray = PackedStringArray()
) -> String:
	var candidates := PackedStringArray()
	for word in words:
		var length := word.length()
		if length < min_len or length > max_len:
			continue
		if _first_letter_excluded(word, exclude_first):
			continue
		candidates.append(word)
	if candidates.is_empty():
		return ""
	return candidates[rng.randi_range(0, candidates.size() - 1)]


## Uniformly picks one phrase whose whitespace-separated word count falls inside
## the inclusive [min_words, max_words] range. Returns "" when nothing matches.
func pick_phrase(rng: SeededRng, min_words: int, max_words: int) -> String:
	var candidates := PackedStringArray()
	for phrase in phrases:
		var count := _phrase_word_count(phrase)
		if count >= min_words and count <= max_words:
			candidates.append(phrase)
	if candidates.is_empty():
		return ""
	return candidates[rng.randi_range(0, candidates.size() - 1)]


func _first_letter_excluded(word: String, exclude_first: PackedStringArray) -> bool:
	if word.is_empty():
		return true
	var first := word.substr(0, 1).to_lower()
	for letter in exclude_first:
		if letter.to_lower() == first:
			return true
	return false


func _phrase_word_count(phrase: String) -> int:
	return phrase.strip_edges().split(" ", false).size()
