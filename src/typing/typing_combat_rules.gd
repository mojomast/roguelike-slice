class_name TypingCombatRules
extends RefCounted
## Pure, deterministic typing-combat rules for Program I. No node, input, time
## or global RNG dependencies: callers pass accuracy, timings, a seeded RNG and
## an optional weapon build (Dictionary, id or object with element/archetype).

enum Kind { REFLECT, CHARGE, PRIORITY, CHAIN, WEAKPOINT, BRANCH, RECOVERY }

const DEFAULT_GRACE_TYPOS := 1
const MAX_CHAIN_DEPTH := 4
const CHARGE_STAGE_TIMES: Array[float] = [0.25, 0.7, 1.4]
const CHARGE_MIN_ACCURACY := 0.5
const PRIORITY_ACCURACY_THRESHOLD := 0.8
const PRIORITY_BONUS := 1.25
const WEAKPOINT_BASE_MULT := 1.5
const WEAKPOINT_ACCURACY_FLOOR := 0.5
const WEAKPOINT_MIN_ACCURACY := 0.5
const REFLECT_BASE_ENERGY := 10.0
const REFLECT_ENERGY_PER_ACCURACY := 10.0
const RECOVERY_MIN_WORD_LENGTH := 3
const RECOVERY_MAX_WORD_LENGTH := 5
const RECOVERY_TIMER_MULT := 1.25
const BRANCH_DEFAULT_OPTION: StringName = &"default"
const DEFAULT_DAMAGE_MULT := 1.0

const KIND_NAMES: Dictionary = {
	Kind.REFLECT: "REFLECT",
	Kind.CHARGE: "CHARGE",
	Kind.PRIORITY: "PRIORITY",
	Kind.CHAIN: "CHAIN",
	Kind.WEAKPOINT: "WEAKPOINT",
	Kind.BRANCH: "BRANCH",
	Kind.RECOVERY: "RECOVERY",
}

## Build interaction hook: weapon element or archetype id -> outcome modifiers.
## Keys: damage_mult (multiplicative), charge_stage_bonus, chain_depth_bonus,
## reflect_redirect_bonus and recovery_word_length_bonus (additive).
const BUILD_MODIFIER_TABLE: Dictionary = {
	"fire": {"damage_mult": 1.2},
	"kinetic": {"damage_mult": 1.1},
	"solar": {"damage_mult": 1.25, "charge_stage_bonus": 1},
	"mirror_engine": {"damage_mult": 1.0, "reflect_redirect_bonus": 1},
	"graviton": {"damage_mult": 1.1, "chain_depth_bonus": 1},
	"chrono": {"damage_mult": 1.15, "recovery_word_length_bonus": 1},
}


## Picks up to n words from a WordBankDef (or plain word list). Words with
## distinct opening letters are chosen first; remaining slots fall back to
## unused words when the bank has fewer distinct openings than requested.
static func pick_words(bank: Variant, n: int, rng: Variant) -> PackedStringArray:
	var out := PackedStringArray()
	if n <= 0 or rng == null:
		return out
	var words := _bank_words(bank)
	if words.is_empty():
		return out
	var seen: Dictionary = {}
	var by_letter: Dictionary = {}
	for raw in words:
		var word := String(raw)
		if word.is_empty() or seen.has(word):
			continue
		seen[word] = true
		var letter := word.substr(0, 1).to_lower()
		if not by_letter.has(letter):
			by_letter[letter] = []
		var bucket: Array = by_letter[letter]
		bucket.append(word)
	var letters: Array = by_letter.keys()
	letters.sort()
	_shuffle(letters, rng)
	var chosen: Dictionary = {}
	for raw_letter in letters:
		if out.size() >= n:
			break
		var letter := String(raw_letter)
		var bucket: Array = by_letter[letter]
		var index := _randi_range(rng, 0, bucket.size() - 1)
		var word := String(bucket[index])
		out.append(word)
		chosen[word] = true
	if out.size() < n:
		var rest: Array = []
		for raw in words:
			var word := String(raw)
			if word.is_empty() or chosen.has(word):
				continue
			chosen[word] = true
			rest.append(word)
		_shuffle(rest, rng)
		for raw in rest:
			if out.size() >= n:
				break
			out.append(String(raw))
	return out


## Resolves a typing outcome payload. optional options may carry grace_typos,
## mistakes, route_option and chain_length.
static func outcome(
	kind: Variant,
	accuracy: float = 1.0,
	time_s: float = 0.0,
	build: Variant = null,
	options: Dictionary = {}
) -> Dictionary:
	var kind_id := _kind_id(kind)
	var acc := clampf(accuracy, 0.0, 1.0)
	var elapsed := maxf(time_s, 0.0)
	var tokens := _build_tokens(build)
	var element := String(tokens["element"])
	var archetype := String(tokens["archetype"])
	var mods := _build_mods(element, archetype)
	var grace := maxi(0, int(options.get("grace_typos", DEFAULT_GRACE_TYPOS)))
	var mistakes := maxi(0, int(options.get("mistakes", 0)))
	var forgiven := mini(mistakes, grace)
	var payload: Dictionary = {
		"kind": kind_id,
		"kind_name": String(KIND_NAMES.get(kind_id, "")),
		"accuracy": acc,
		"time_s": elapsed,
		"grace_typos": grace,
		"mistakes": mistakes,
		"mistakes_forgiven": forgiven,
		"penalized_mistakes": mistakes - forgiven,
		"element": element,
		"archetype": archetype,
		"damage_mult": float(mods.get("damage_mult", DEFAULT_DAMAGE_MULT)),
		"build_mods": mods.duplicate(true),
	}
	match kind_id:
		Kind.REFLECT:
			var redirects := 1 + int(mods.get("reflect_redirect_bonus", 0))
			payload["redirects"] = redirects
			payload["reflected_energy"] = (
				REFLECT_BASE_ENERGY + REFLECT_ENERGY_PER_ACCURACY * acc
			) * redirects
			payload["redirects_attached_energy"] = true
		Kind.CHARGE:
			var stage := 0
			for raw_threshold in CHARGE_STAGE_TIMES:
				if elapsed >= float(raw_threshold):
					stage += 1
			stage += int(mods.get("charge_stage_bonus", 0))
			if acc < CHARGE_MIN_ACCURACY:
				stage -= 1
			stage = clampi(stage, 0, CHARGE_STAGE_TIMES.size())
			payload["charge_stage"] = stage
			payload["charge_max_stage"] = CHARGE_STAGE_TIMES.size()
			payload["charge_quality"] = acc
		Kind.PRIORITY:
			var priority := acc >= PRIORITY_ACCURACY_THRESHOLD
			payload["priority"] = priority
			payload["priority_bonus"] = PRIORITY_BONUS if priority else 1.0
		Kind.CHAIN:
			var acc_depth := 1 + int(floor(acc * float(MAX_CHAIN_DEPTH - 1)))
			var requested_depth := maxi(0, int(options.get("chain_length", 0)))
			var depth := maxi(acc_depth, requested_depth)
			depth += int(mods.get("chain_depth_bonus", 0))
			depth = clampi(depth, 1, MAX_CHAIN_DEPTH)
			payload["chain_depth"] = depth
			payload["chain_linked"] = depth
			payload["chain_max_depth"] = MAX_CHAIN_DEPTH
			payload["chain_cascade"] = depth > 1
		Kind.WEAKPOINT:
			var weakpoint_hit := acc >= WEAKPOINT_MIN_ACCURACY
			payload["weakpoint_hit"] = weakpoint_hit
			payload["weakpoint_mult"] = (
				WEAKPOINT_BASE_MULT * (WEAKPOINT_ACCURACY_FLOOR + (1.0 - WEAKPOINT_ACCURACY_FLOOR) * acc)
				if weakpoint_hit
				else 1.0
			)
		Kind.BRANCH:
			var raw_route: Variant = options.get(
				"route_option", options.get("route", BRANCH_DEFAULT_OPTION)
			)
			var route := StringName(String(raw_route))
			if route == &"":
				route = BRANCH_DEFAULT_OPTION
			payload["route_option"] = route
			payload["route_selected"] = true
		Kind.RECOVERY:
			var max_len := RECOVERY_MAX_WORD_LENGTH + int(
				mods.get("recovery_word_length_bonus", 0)
			)
			payload["max_word_length"] = max_len
			payload["word_band"] = [RECOVERY_MIN_WORD_LENGTH, max_len]
			payload["accessible"] = true
			payload["timer_mult"] = RECOVERY_TIMER_MULT
	return payload


## How many mistakes remain penalised after the typo grace is applied.
static func mistakes_after_grace(
	mistakes: int,
	grace_typos: int = DEFAULT_GRACE_TYPOS
) -> int:
	return maxi(0, mistakes - maxi(0, grace_typos))


## True when this mistake is covered by the configured typo grace.
static func typo_forgiven(
	mistakes: int,
	grace_typos: int = DEFAULT_GRACE_TYPOS
) -> bool:
	return mistakes > 0 and mistakes <= maxi(0, grace_typos)


static func _kind_id(kind: Variant) -> int:
	if typeof(kind) == TYPE_INT:
		var value := int(kind)
		if value >= 0 and value < KIND_NAMES.size():
			return value
		return -1
	var text := String(kind).to_upper()
	for id in KIND_NAMES:
		if String(KIND_NAMES[id]) == text:
			return int(id)
	return -1


static func _bank_words(bank: Variant) -> PackedStringArray:
	if bank == null:
		return PackedStringArray()
	if bank is WordBankDef:
		return (bank as WordBankDef).words
	if bank is PackedStringArray:
		return bank as PackedStringArray
	if bank is Array:
		var out := PackedStringArray()
		var rows: Array = bank as Array
		for row in rows:
			out.append(String(row))
		return out
	if bank is Dictionary:
		var data: Dictionary = bank as Dictionary
		var raw: Variant = data.get("words", PackedStringArray())
		if raw is PackedStringArray:
			return raw as PackedStringArray
		if raw is Array:
			var out := PackedStringArray()
			var rows: Array = raw as Array
			for row in rows:
				out.append(String(row))
			return out
	return PackedStringArray()


static func _build_tokens(build: Variant) -> Dictionary:
	var tokens: Dictionary = {"element": "", "archetype": ""}
	if build == null:
		return tokens
	if build is Dictionary:
		var data: Dictionary = build as Dictionary
		tokens["element"] = String(data.get("element", data.get("element_id", "")))
		tokens["archetype"] = String(data.get("archetype", data.get("archetype_id", "")))
	elif build is String or build is StringName:
		tokens["archetype"] = String(build)
	elif build is Object:
		var obj: Object = build as Object
		tokens["element"] = String(
			_object_property(obj, "element", _object_property(obj, "element_id", ""))
		)
		tokens["archetype"] = String(
			_object_property(obj, "archetype", _object_property(obj, "archetype_id", ""))
		)
	return tokens


static func _object_property(obj: Object, property_name: String, fallback: Variant) -> Variant:
	for raw_info in obj.get_property_list():
		var info: Dictionary = raw_info as Dictionary
		if String(info.get("name", "")) == property_name:
			return obj.get(property_name)
	return fallback


static func _build_mods(element: String, archetype: String) -> Dictionary:
	var mods: Dictionary = {"damage_mult": DEFAULT_DAMAGE_MULT}
	for raw_token in [element, archetype]:
		var token := String(raw_token)
		if token.is_empty() or not BUILD_MODIFIER_TABLE.has(token):
			continue
		var row: Dictionary = BUILD_MODIFIER_TABLE[token] as Dictionary
		for raw_key in row:
			var key := String(raw_key)
			var value: Variant = row[raw_key]
			if key == "damage_mult":
				mods[key] = float(mods.get(key, DEFAULT_DAMAGE_MULT)) * float(value)
			else:
				mods[key] = int(mods.get(key, 0)) + int(value)
	return mods


static func _randi_range(rng: Variant, lo: int, hi: int) -> int:
	if hi <= lo:
		return lo
	if rng is SeededRng:
		return (rng as SeededRng).randi_range(lo, hi)
	if rng is RandomNumberGenerator:
		return (rng as RandomNumberGenerator).randi_range(lo, hi)
	return lo


static func _shuffle(items: Array, rng: Variant) -> void:
	for i in range(items.size() - 1, 0, -1):
		var j := _randi_range(rng, 0, i)
		var tmp: Variant = items[i]
		items[i] = items[j]
		items[j] = tmp
