class_name TypingCombatBridge
extends RefCounted

signal outcome_resolved(payload: Dictionary)

const ENABLED_META: StringName = &"typing_combat"
const OPTIONS_META: StringName = &"typing_combat_options"
const WORD_SETS_META: StringName = &"typing_combat_sets"
const DEFAULT_RECOVERY_WORDS := 1
const OUTCOME_CYCLE: Array[String] = [
	"REFLECT", "CHARGE", "PRIORITY", "CHAIN", "WEAKPOINT", "BRANCH", "RECOVERY",
]
const ARCHETYPE_ALIASES: Dictionary = {
	&"mirror_engine": &"mirror_engine",
	&"solar_lance": &"solar",
	&"graviton_well": &"graviton",
	&"chrono_fracture": &"chrono",
}

var _segment: TypingSegmentDef
var _word_kinds: Dictionary = {}
var _targets: Dictionary = {}
var _completed := 0
var _offer_branch := false
var _recovery_left := 0
var _recovery_min := TypingCombatRules.RECOVERY_MIN_WORD_LENGTH
var _recovery_max := TypingCombatRules.RECOVERY_MAX_WORD_LENGTH


static func enabled(segment: TypingSegmentDef) -> bool:
	return segment != null and bool(segment.get_meta(ENABLED_META, false))


static func build_ids(
	weapon_id: StringName,
	archetype_id: StringName,
	element_id: StringName
) -> Dictionary:
	var mapped := StringName(String(ARCHETYPE_ALIASES.get(archetype_id, archetype_id)))
	return {
		"weapon_id": weapon_id,
		"element": String(element_id),
		"archetype": String(mapped),
	}


func active() -> bool:
	return enabled(_segment)


func begin(segment: TypingSegmentDef) -> void:
	_segment = segment if enabled(segment) else null
	_word_kinds.clear()
	_targets.clear()
	_completed = 0
	_offer_branch = _segment != null and _options().has("route_option")
	_recovery_left = 0
	_recovery_min = TypingCombatRules.RECOVERY_MIN_WORD_LENGTH
	_recovery_max = TypingCombatRules.RECOVERY_MAX_WORD_LENGTH
	if _segment != null:
		_index_word_sets()


func end() -> void:
	begin(null)


func note_target_locked(target_id: int, now: float) -> void:
	if not active() or _targets.has(target_id):
		return
	_targets[target_id] = {"started": now, "letters": 0, "mistakes": 0}


func note_letter(target_id: int) -> void:
	if not active() or not _targets.has(target_id):
		return
	var target: Dictionary = _targets[target_id]
	target["letters"] = int(target.get("letters", 0)) + 1


func note_mistake(target_id: int) -> void:
	if not active() or not _targets.has(target_id):
		return
	var target: Dictionary = _targets[target_id]
	target["mistakes"] = int(target.get("mistakes", 0)) + 1


func pick_word(
	min_len: int,
	max_len: int,
	rng: SeededRng,
	exclude_first: PackedStringArray
) -> String:
	if not active() or _segment.word_bank == null or rng == null:
		return ""
	var low := min_len
	var high := max_len
	var recovering := _recovery_left > 0
	if recovering:
		low = maxi(low, _recovery_min)
		high = mini(high, _recovery_max)
	var candidates := _candidates(low, high, exclude_first)
	# Offer a route before random draws can fill every carrier slot.
	if _offer_branch and not recovering:
		var routes := PackedStringArray()
		for word in candidates:
			if _word_kinds.get(word) == "BRANCH":
				routes.append(word)
		if not routes.is_empty():
			candidates = routes
	if candidates.is_empty() and recovering:
		_recovery_left = 0
		return pick_word(min_len, max_len, rng, exclude_first)
	var picked := TypingCombatRules.pick_words(candidates, 1, rng)
	if picked.is_empty():
		return ""
	_offer_branch = false
	if recovering:
		_recovery_left -= 1
	return picked[0]


func complete_word(
	target_id: int,
	word: String,
	build: Dictionary,
	now: float
) -> Dictionary:
	if not active():
		return {}
	var target: Dictionary = _targets.get(target_id, {
		"started": now,
		"letters": word.length(),
		"mistakes": 0,
	})
	var letters := int(target.get("letters", word.length()))
	var mistakes := int(target.get("mistakes", 0))
	var attempts := letters + mistakes
	var accuracy := float(letters) / float(attempts) if attempts > 0 else 1.0
	var options := _options()
	options["mistakes"] = mistakes
	var requested := _kind_for(word)
	var kind := requested
	var grace := maxi(0, int(options.get("grace_typos", TypingCombatRules.DEFAULT_GRACE_TYPOS)))
	if TypingCombatRules.mistakes_after_grace(mistakes, grace) > 0:
		kind = "RECOVERY"
	var started := float(target.get("started", now))
	var payload := TypingCombatRules.outcome(
		kind, accuracy, maxf(0.0, now - started), build, options
	)
	payload["target_id"] = target_id
	payload["word"] = word
	payload["segment_id"] = _segment.id
	payload["weapon_id"] = build.get("weapon_id", &"")
	payload["requested_kind"] = requested
	if kind == "RECOVERY":
		_set_recovery(payload, options)
	_targets.erase(target_id)
	_completed += 1
	outcome_resolved.emit(payload)
	return payload


func recovery_words_left() -> int:
	return _recovery_left


func _candidates(
	min_len: int,
	max_len: int,
	exclude_first: PackedStringArray
) -> PackedStringArray:
	var out := PackedStringArray()
	for word in _segment.word_bank.words:
		if word.length() < min_len or word.length() > max_len:
			continue
		var first := word.substr(0, 1).to_lower()
		var excluded := false
		for raw_letter in exclude_first:
			if String(raw_letter).to_lower() == first:
				excluded = true
				break
		if not excluded:
			out.append(word)
	return out


func _kind_for(word: String) -> String:
	if _word_kinds.has(word):
		return String(_word_kinds[word])
	return OUTCOME_CYCLE[_completed % OUTCOME_CYCLE.size()]


func _options() -> Dictionary:
	if _segment == null or not _segment.has_meta(OPTIONS_META):
		return {}
	var raw: Variant = _segment.get_meta(OPTIONS_META)
	if raw is Dictionary:
		return (raw as Dictionary).duplicate(true)
	return {}


func _set_recovery(payload: Dictionary, options: Dictionary) -> void:
	var band: Variant = payload.get("word_band", [])
	if band is Array and (band as Array).size() == 2:
		_recovery_min = int(band[0])
		_recovery_max = int(band[1])
	_recovery_left = maxi(1, int(options.get("recovery_words", DEFAULT_RECOVERY_WORDS)))


func _index_word_sets() -> void:
	var bank := _segment.word_bank
	if bank == null or not bank.has_meta(WORD_SETS_META):
		return
	var raw: Variant = bank.get_meta(WORD_SETS_META)
	if not raw is Dictionary:
		return
	var sets: Dictionary = raw as Dictionary
	for raw_kind in sets:
		var kind := String(raw_kind).to_upper()
		if not OUTCOME_CYCLE.has(kind):
			continue
		var words: Variant = sets[raw_kind]
		if not (words is Array or words is PackedStringArray):
			continue
		for raw_word in words:
			_word_kinds[String(raw_word)] = kind
