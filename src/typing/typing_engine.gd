class_name TypingEngine
extends RefCounted
## Pure typing-mode logic: targets, locking, mistakes, combo and scoring.
## No drawing and no input reading; later tickets feed it key strings and wire
## its signals into GameWorld. Deterministic: no RNG, no Time/OS calls.

signal target_locked(id: int)
signal target_released(id: int)
signal letter_accepted(id: int, index: int, ch: String)
signal mistake(id: int, expected: String, got: String)
signal word_completed(id: int, word: String, chips: int)
signal phrase_completed(phrase_id: int, text: String)
## combo is the new running combo, tier the tier it now belongs to.
signal combo_changed(combo: int, tier: int)

## Base chips for finishing a word, regardless of length.
const WORD_CHIP_BASE := 10
## Extra chips per letter beyond WORD_CHIP_BONUS_AFTER.
const WORD_CHIP_BONUS_PER_LETTER := 5
const WORD_CHIP_BONUS_AFTER := 6
## Finishing a whole phrase pays this per word.
const PHRASE_BONUS_PER_WORD := 25
## Mult gained per combo tier.
const MULT_PER_TIER := 0.5
## Mult gained per point of combo.
const MULT_PER_COMBO := 0.02

## Two targets may advertise the same first letter when true.
var allow_shared_first := false

var combo := 0
var chips := 0
var letters_typed := 0
var mistakes_total := 0

var _profile: TypingDifficultyDef
var _targets: Dictionary = {}
var _order: Array[int] = []
var _next_id := 1
var _phrases: Dictionary = {}
var _next_phrase_id := 1
var _locked := 0
var _consecutive_mistakes := 0


func _init() -> void:
	_profile = TypingDifficultyDef.new()


## Installs the difficulty profile and clears all run state.
func setup(profile: TypingDifficultyDef) -> void:
	_profile = profile if profile != null else TypingDifficultyDef.new()
	_targets.clear()
	_order.clear()
	_phrases.clear()
	_next_id = 1
	_next_phrase_id = 1
	_locked = 0
	combo = 0
	chips = 0
	letters_typed = 0
	mistakes_total = 0
	_consecutive_mistakes = 0


## Adds a standalone word. Returns its id, or -1 when another lockable live
## target already starts with the same normalized first letter and sharing is
## not allowed.
func add_target(text: String, urgency: float = 0.0) -> int:
	var norm := _normalize(text)
	if not allow_shared_first:
		var first := _first_char(norm)
		if first != "" and _has_lockable_first(first):
			return -1
	return _create_target(norm, urgency, 0, 0)


## Adds a phrase: every word becomes a target, but only the current word is
## lockable. Returns the phrase id.
func add_phrase(words: PackedStringArray, urgency: float = 0.0) -> int:
	var phrase_id := _next_phrase_id
	_next_phrase_id += 1
	var norm_words: Array[String] = []
	var ids: Array[int] = []
	for word in words:
		var norm := _normalize(word)
		var index := norm_words.size()
		norm_words.append(norm)
		ids.append(_create_target(norm, urgency, phrase_id, index))
	_phrases[phrase_id] = {"words": norm_words, "ids": ids, "index": 0}
	return phrase_id


func remove_target(id: int) -> void:
	if not _targets.has(id):
		return
	if _locked == id:
		_locked = 0
		target_released.emit(id)
	_targets.erase(id)
	_order.erase(id)


func set_urgency(id: int, value: float) -> void:
	if not _targets.has(id):
		return
	var target: Dictionary = _targets[id]
	target["urgency"] = value


func targets() -> PackedInt32Array:
	var out := PackedInt32Array()
	for id in _order:
		out.append(id)
	return out


func text(id: int) -> String:
	if not _targets.has(id):
		return ""
	var target: Dictionary = _targets[id]
	return String(target["text"])


func progress(id: int) -> int:
	if not _targets.has(id):
		return 0
	var target: Dictionary = _targets[id]
	return int(target["progress"])


func remaining(id: int) -> String:
	return _remaining_text(id)


func locked() -> int:
	return _locked


func first_letters_in_use() -> PackedStringArray:
	var out := PackedStringArray()
	for id in _order:
		if not _is_lockable(id):
			continue
		var letter := _expected_char(id)
		if letter != "" and not out.has(letter):
			out.append(letter)
	return out


func next_expected() -> String:
	if _locked == 0:
		return ""
	return _expected_char(_locked)


## Feeds one key. `deflected` marks keys that already deflected a projectile;
## a deflected key that matches nothing is ignored instead of punished.
func feed(ch: String, deflected: bool = false) -> Dictionary:
	var result := {"accepted": false, "target": 0, "completed": false, "mistake": false}
	var key := _normalize(ch)
	if _profile.any_key_counts:
		return _feed_any_key(key)

	if _locked != 0 and not _targets.has(_locked):
		_locked = 0
	if _locked != 0:
		return _feed_locked(key, ch, deflected)

	var candidate := _find_lock_candidate(key)
	if candidate == 0:
		if deflected:
			return result
		_register_mistake(0, "", ch)
		result["mistake"] = true
		return result

	_lock(candidate)
	return _accept_letter(candidate, key)


## Releases the lock without penalty; the word keeps its progress.
func backspace() -> void:
	if _locked != 0:
		var id := _locked
		_locked = 0
		target_released.emit(id)


func tier() -> int:
	var out := 0
	for start in _profile.combo_tiers:
		if combo >= int(start):
			out += 1
		else:
			break
	return out


func mult() -> float:
	return 1.0 + MULT_PER_TIER * float(tier()) + MULT_PER_COMBO * float(combo)


func score() -> int:
	return int(floor(float(chips) * mult()))


func accuracy() -> float:
	var attempts := letters_typed + mistakes_total
	if attempts == 0:
		return 1.0
	return float(letters_typed) / float(attempts)


func _feed_any_key(key: String) -> Dictionary:
	var result := {"accepted": false, "target": 0, "completed": false, "mistake": false}
	if _locked != 0 and not _targets.has(_locked):
		_locked = 0
	var id := _locked
	if id == 0:
		id = _most_urgent_lockable()
		if id == 0:
			return result
		_lock(id)
	return _accept_letter(id, key)


func _feed_locked(key: String, raw: String, deflected: bool) -> Dictionary:
	var result := {"accepted": false, "target": 0, "completed": false, "mistake": false}
	var id := _locked
	var expected := _expected_char(id)
	if key != "" and key == expected:
		return _accept_letter(id, key)
	if deflected:
		return result
	result["target"] = id
	_register_mistake(id, expected, raw)
	result["mistake"] = true
	if _profile.mistake_resets_word:
		var target: Dictionary = _targets[id]
		target["progress"] = 0
		_locked = 0
		target_released.emit(id)
	return result


func _accept_letter(id: int, _key: String) -> Dictionary:
	var result := {"accepted": false, "target": 0, "completed": false, "mistake": false}
	if not _targets.has(id):
		return result
	var target: Dictionary = _targets[id]
	var index := int(target["progress"])
	var word := String(target["text"])
	if index >= word.length():
		return result
	var real_ch := word.substr(index, 1)
	target["progress"] = index + 1
	letters_typed += 1
	_consecutive_mistakes = 0
	result["accepted"] = true
	result["target"] = id
	letter_accepted.emit(id, index, real_ch)
	if int(target["progress"]) >= word.length():
		_complete_word(id)
		result["completed"] = true
	return result


func _complete_word(id: int) -> void:
	if not _targets.has(id):
		return
	var target: Dictionary = _targets[id]
	var word := String(target["text"])
	var phrase_id := int(target["phrase"])
	var word_index := int(target["word_index"])
	var awarded := _word_chips(word.length())
	chips += awarded
	if _locked == id:
		_locked = 0
		target_released.emit(id)
	_targets.erase(id)
	_order.erase(id)
	word_completed.emit(id, word, awarded)
	_set_combo(combo + 1)
	if phrase_id != 0 and _phrases.has(phrase_id):
		_advance_phrase(phrase_id, word_index)


func _advance_phrase(phrase_id: int, _word_index: int) -> void:
	var phrase: Dictionary = _phrases[phrase_id]
	var words: Array = phrase["words"]
	var index := int(phrase["index"]) + 1
	phrase["index"] = index
	if index < words.size():
		return
	var text := _join_words(words)
	chips += PHRASE_BONUS_PER_WORD * words.size()
	_phrases.erase(phrase_id)
	phrase_completed.emit(phrase_id, text)


func _register_mistake(id: int, expected: String, got: String) -> void:
	mistakes_total += 1
	_consecutive_mistakes += 1
	match _profile.mistake_rule:
		TypingDifficultyDef.MistakeRule.STEP_AFTER_N:
			var need := maxi(1, _profile.mistakes_before_step)
			if _consecutive_mistakes >= need:
				_drop_one_tier()
				_consecutive_mistakes = 0
		TypingDifficultyDef.MistakeRule.STEP:
			_drop_one_tier()
		TypingDifficultyDef.MistakeRule.RESET:
			_set_combo(0)
		_:
			pass
	mistake.emit(id, expected, got)


func _drop_one_tier() -> void:
	var current := tier()
	var next_combo := 0
	if current >= 2:
		next_combo = int(_profile.combo_tiers[current - 2])
	_set_combo(next_combo)


func _set_combo(value: int) -> void:
	var old_combo := combo
	var old_tier := tier()
	combo = maxi(0, value)
	var new_tier := tier()
	if combo != old_combo or new_tier != old_tier:
		combo_changed.emit(combo, new_tier)


func _create_target(norm: String, urgency: float, phrase_id: int, word_index: int) -> int:
	var id := _next_id
	_next_id += 1
	_targets[id] = {
		"text": norm,
		"progress": 0,
		"urgency": urgency,
		"phrase": phrase_id,
		"word_index": word_index,
	}
	_order.append(id)
	return id


func _lock(id: int) -> void:
	_locked = id
	target_locked.emit(id)


func _find_lock_candidate(key: String) -> int:
	if key == "":
		return 0
	var best := 0
	var best_urgency := -INF
	for id in _order:
		if not _is_lockable(id):
			continue
		if _expected_char(id) != key:
			continue
		var target: Dictionary = _targets[id]
		var urgency := float(target["urgency"])
		if best == 0 or urgency > best_urgency:
			best = id
			best_urgency = urgency
	return best


func _most_urgent_lockable() -> int:
	var best := 0
	var best_urgency := -INF
	for id in _order:
		if not _is_lockable(id):
			continue
		var target: Dictionary = _targets[id]
		var urgency := float(target["urgency"])
		if best == 0 or urgency > best_urgency:
			best = id
			best_urgency = urgency
	return best


func _has_lockable_first(first: String) -> bool:
	for id in _order:
		if not _is_lockable(id):
			continue
		if _expected_char(id) == first:
			return true
	return false


func _is_lockable(id: int) -> bool:
	if not _targets.has(id):
		return false
	var target: Dictionary = _targets[id]
	var phrase_id := int(target["phrase"])
	if phrase_id == 0 or not _phrases.has(phrase_id):
		return true
	var phrase: Dictionary = _phrases[phrase_id]
	return int(target["word_index"]) == int(phrase["index"])


func _remaining_text(id: int) -> String:
	if not _targets.has(id):
		return ""
	var target: Dictionary = _targets[id]
	var word := String(target["text"])
	var index := int(target["progress"])
	if index >= word.length():
		return ""
	return word.substr(index)


func _expected_char(id: int) -> String:
	var rest := _remaining_text(id)
	if rest == "":
		return ""
	return rest.substr(0, 1)


func _first_char(value: String) -> String:
	if value == "":
		return ""
	return value.substr(0, 1)


func _word_chips(length: int) -> int:
	var bonus := maxi(0, length - WORD_CHIP_BONUS_AFTER)
	return WORD_CHIP_BASE * length + WORD_CHIP_BONUS_PER_LETTER * bonus


func _join_words(words: Array) -> String:
	var parts := PackedStringArray()
	for word in words:
		parts.append(String(word))
	return " ".join(parts)


func _normalize(value: String) -> String:
	var out := ""
	for i in value.length():
		var ch := value.substr(i, 1)
		if not _profile.case_sensitive:
			ch = ch.to_lower()
		if not _profile.require_punctuation and not _is_word_char(ch):
			continue
		out += ch
	return out


func _is_word_char(ch: String) -> bool:
	if ch == " ":
		return true
	if ch.to_lower() != ch.to_upper():
		return true
	return ch >= "0" and ch <= "9"
