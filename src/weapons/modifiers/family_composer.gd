class_name FamilyComposer
extends RefCounted
## Composes modifier picks by family slot instead of merging every number with max().
## Slots: one delivery, one movement, up to three elements, up to three triggers
## and at most one transformation. Delivery and movement replace the profile;
## element and trigger params add with caps; transformation params multiply with
## caps. The result is pure data and carries a sorted family:id signature.
##
## A pick is {"family": StringName, "id": StringName, "params": Dictionary}.
## Single-slot picks with a "priority" param beat lower ones; ties resolve by
## canonical id/param key, so pick order never changes the result.

const FAMILY_DELIVERY := &"delivery"
const FAMILY_MOVEMENT := &"movement"
const FAMILY_ELEMENT := &"element"
const FAMILY_TRIGGER := &"trigger"
const FAMILY_TRANSFORMATION := &"transformation"

const ALL_FAMILIES: Array[StringName] = [
	FAMILY_DELIVERY, FAMILY_MOVEMENT, FAMILY_ELEMENT,
	FAMILY_TRIGGER, FAMILY_TRANSFORMATION,
]

const MAX_DELIVERIES := 1
const MAX_MOVEMENTS := 1
const MAX_ELEMENTS := 3
const MAX_TRIGGERS := 3
const MAX_TRANSFORMATIONS := 1
const MAX_REACTIONS := 3
const MAX_ELEMENT_STACKS := 3
const MAX_TRIGGER_STACKS := 3

const BASE_COUNT := 1
const BASE_SPEED := 480.0
const BASE_LIFE := 0.75
const BASE_RADIUS := 10.0
const BASE_SPREAD := 0.0
const BASE_DAMAGE := 1.0
const BASE_PIERCE := 0
const BASE_BOUNCES := 0
const BASE_CHAIN := 0
const BASE_HOMING := 0.0
const BASE_MOTION := 0

const MAX_COUNT := 12
const MIN_SPEED := 40.0
const MAX_SPEED := 2000.0
const MIN_LIFE := 0.05
const MAX_LIFE := 3.0
const MAX_RADIUS := 32.0
const MAX_SPREAD := 180.0
const MIN_DAMAGE := 0.1
const MAX_DAMAGE := 12.0
const MAX_PIERCE := 8
const MAX_BOUNCES := 8
const MAX_CHAIN := 6
const MAX_HOMING := 16.0
const MIN_SPEED_MULT := 0.5
const MAX_SPEED_MULT := 1.5

## Additive per-key (min, max) bounds for element and trigger params.
const ELEMENT_ADD_CAPS := {
	"damage_scale": Vector2(0.0, 2.5),
	"duration": Vector2(0.0, 4.0),
	"chance": Vector2(0.0, 1.0),
	"count": Vector2(0.0, 8.0),
	"radius": Vector2(0.0, 160.0),
}
const TRIGGER_ADD_CAPS := {
	"damage_scale": Vector2(0.0, 2.5),
	"duration": Vector2(0.0, 4.0),
	"chance": Vector2(0.0, 1.0),
	"count": Vector2(0.0, 8.0),
	"radius": Vector2(0.0, 160.0),
}
## Multiplicative per-stat (min, max) bounds for the single transformation slot.
const TRANSFORMATION_MULT_CAPS := {
	"damage": Vector2(0.25, 2.0),
	"speed": Vector2(0.5, 1.5),
	"life": Vector2(0.5, 1.5),
	"radius": Vector2(0.5, 1.8),
	"spread": Vector2(0.5, 2.0),
	"count": Vector2(1.0, 2.0),
}

static func compose(base: Dictionary, picks: Array[Dictionary]) -> Dictionary:
	var stats: Dictionary = {
		"delivery": StringName(base.get("delivery", &"standard")),
		"movement": StringName(base.get("movement", &"none")),
		"transformation": StringName(base.get("transformation", &"none")),
		"count": clampi(_int_value(base, "count", BASE_COUNT), 1, MAX_COUNT),
		"speed": clampf(_float_value(base, "speed", BASE_SPEED), MIN_SPEED, MAX_SPEED),
		"life": clampf(_float_value(base, "life", BASE_LIFE), MIN_LIFE, MAX_LIFE),
		"radius": clampf(_float_value(base, "radius", BASE_RADIUS), 0.0, MAX_RADIUS),
		"spread": clampf(_float_value(base, "spread", BASE_SPREAD), 0.0, MAX_SPREAD),
		"damage": clampf(_float_value(base, "damage", BASE_DAMAGE), MIN_DAMAGE, MAX_DAMAGE),
		"pierce": clampi(_int_value(base, "pierce", BASE_PIERCE), 0, MAX_PIERCE),
		"bounces": clampi(_int_value(base, "bounces", BASE_BOUNCES), 0, MAX_BOUNCES),
		"chain": clampi(_int_value(base, "chain", BASE_CHAIN), 0, MAX_CHAIN),
		"homing": clampf(_float_value(base, "homing", BASE_HOMING), 0.0, MAX_HOMING),
		"motion": maxi(0, _int_value(base, "motion", BASE_MOTION)),
		"split": maxi(0, _int_value(base, "split", 0)),
		"helix": maxf(0.0, _float_value(base, "helix", 0.0)),
		"returning": bool(base.get("returning", false)),
		"phase": bool(base.get("phase", false)),
	}

	var canonical := _normalize(picks)
	var deliveries: Array[Dictionary] = []
	var movements: Array[Dictionary] = []
	var elements: Array[Dictionary] = []
	var triggers: Array[Dictionary] = []
	var transformations: Array[Dictionary] = []
	var tokens: PackedStringArray = PackedStringArray()
	for pick: Dictionary in canonical:
		var family: StringName = StringName(pick["family"])
		var id: StringName = StringName(pick["id"])
		tokens.append("%s:%s" % [String(family), String(id)])
		match family:
			FAMILY_DELIVERY:
				deliveries.append(pick)
			FAMILY_MOVEMENT:
				movements.append(pick)
			FAMILY_ELEMENT:
				elements.append(pick)
			FAMILY_TRIGGER:
				triggers.append(pick)
			FAMILY_TRANSFORMATION:
				transformations.append(pick)

	var delivery_pick := _winner(deliveries)
	if not delivery_pick.is_empty():
		_apply_delivery(stats, delivery_pick)
	var movement_pick := _winner(movements)
	if not movement_pick.is_empty():
		_apply_movement(stats, movement_pick)

	var element_counts: Dictionary = {}
	var trigger_counts: Dictionary = {}
	for pick: Dictionary in elements:
		var element_id: StringName = StringName(pick["id"])
		element_counts[element_id] = mini(
			int(element_counts.get(element_id, 0)) + 1, MAX_ELEMENT_STACKS)
	for pick: Dictionary in triggers:
		var trigger_id: StringName = StringName(pick["id"])
		trigger_counts[trigger_id] = mini(
			int(trigger_counts.get(trigger_id, 0)) + 1, MAX_TRIGGER_STACKS)

	var element_ids := _bounded_ids(element_counts, MAX_ELEMENTS)
	var trigger_ids := _bounded_ids(trigger_counts, MAX_TRIGGERS)
	var live_elements := _bounded_picks(elements, element_counts, element_ids)
	var live_triggers := _bounded_picks(triggers, trigger_counts, trigger_ids)
	stats["elements"] = element_ids
	stats["element_stacks"] = _stacks_in_order(element_counts, element_ids)
	stats["element_params"] = _sum_additive(live_elements, ELEMENT_ADD_CAPS)
	stats["element_params_by_id"] = _params_by_id(live_elements, element_ids, ELEMENT_ADD_CAPS)
	stats["triggers"] = trigger_ids
	stats["trigger_stacks"] = _stacks_in_order(trigger_counts, trigger_ids)
	stats["trigger_params"] = _sum_additive(live_triggers, TRIGGER_ADD_CAPS)
	stats["trigger_params_by_id"] = _params_by_id(live_triggers, trigger_ids, TRIGGER_ADD_CAPS)
	stats["reactions"] = _reactions_for(element_ids)

	var transformation_pick := _winner(transformations)
	if not transformation_pick.is_empty():
		_apply_transformation(stats, transformation_pick)

	stats["damage_scale"] = stats["damage"]
	stats["signature"] = "|".join(tokens)
	return stats


## Canonical params are part of a cache revision; the display signature alone
## intentionally contains only family/id tokens for compatibility.
static func params_signature(picks: Array[Dictionary]) -> String:
	var canonical := _normalize(picks)
	var tokens := PackedStringArray()
	for pick: Dictionary in canonical:
		tokens.append(String(pick["key"]))
	return "|".join(tokens)


static func _normalize(picks: Array[Dictionary]) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for raw: Dictionary in picks:
		var family := StringName(raw.get("family", &""))
		var id := StringName(raw.get("id", &""))
		if id == &"" or not ALL_FAMILIES.has(family):
			continue
		var params: Dictionary = {}
		var raw_params: Variant = raw.get("params", {})
		if typeof(raw_params) == TYPE_DICTIONARY:
			params = raw_params
		out.append({
			"family": family,
			"id": id,
			"params": params,
			"key": _canonical_key(family, id, params),
		})
	out.sort_custom(_pick_before)
	return out


static func _pick_before(a: Dictionary, b: Dictionary) -> bool:
	return String(a.get("key", "")) < String(b.get("key", ""))


static func _canonical_key(family: StringName, id: StringName, params: Dictionary) -> String:
	var keys: Array = params.keys()
	keys.sort()
	var parts: PackedStringArray = PackedStringArray()
	for raw_key: Variant in keys:
		var key := String(raw_key)
		parts.append("%s=%s" % [key, _value_key(params[raw_key])])
	return "%s|%s|%s" % [String(family), String(id), ",".join(parts)]


static func _value_key(value: Variant) -> String:
	match typeof(value):
		TYPE_INT:
			return str(int(value))
		TYPE_FLOAT:
			return "%.6f" % float(value)
		TYPE_BOOL:
			return "1" if bool(value) else "0"
		_:
			return String(value)


static func _winner(candidates: Array[Dictionary]) -> Dictionary:
	if candidates.is_empty():
		return {}
	var best: Dictionary = candidates[0]
	var best_priority := _pick_priority(best)
	for i in range(1, candidates.size()):
		var candidate: Dictionary = candidates[i]
		var priority := _pick_priority(candidate)
		if priority > best_priority:
			best = candidate
			best_priority = priority
		elif priority == best_priority and String(candidate["key"]) > String(best["key"]):
			best = candidate
	return best


static func _pick_priority(pick: Dictionary) -> float:
	var params: Dictionary = pick["params"]
	return _param_float(params, "priority", 0.0)


static func _apply_delivery(stats: Dictionary, pick: Dictionary) -> void:
	var params: Dictionary = pick["params"]
	stats["delivery"] = StringName(pick["id"])
	stats["count"] = clampi(_param_int(params, "count", BASE_COUNT), 1, MAX_COUNT)
	stats["speed"] = clampf(_param_float(params, "speed", BASE_SPEED), MIN_SPEED, MAX_SPEED)
	stats["life"] = clampf(_param_float(params, "life", BASE_LIFE), MIN_LIFE, MAX_LIFE)
	stats["radius"] = clampf(_param_float(params, "radius", BASE_RADIUS), 0.0, MAX_RADIUS)
	stats["spread"] = clampf(_param_float(params, "spread", BASE_SPREAD), 0.0, MAX_SPREAD)
	stats["motion"] = maxi(0, _param_int(params, "motion", int(stats["motion"])))
	stats["pierce"] = clampi(_param_int(params, "pierce", int(stats["pierce"])), 0, MAX_PIERCE)
	stats["bounces"] = clampi(_param_int(params, "bounces", int(stats["bounces"])), 0, MAX_BOUNCES)
	stats["split"] = maxi(0, _param_int(params, "split", int(stats["split"])))
	stats["chain"] = clampi(_param_int(params, "chain", int(stats["chain"])), 0, MAX_CHAIN)
	stats["helix"] = maxf(0.0, _param_float(params, "helix", float(stats["helix"])))
	stats["returning"] = bool(params.get("returning", stats["returning"]))
	stats["phase"] = bool(params.get("phase", stats["phase"]))


static func _apply_movement(stats: Dictionary, pick: Dictionary) -> void:
	var params: Dictionary = pick["params"]
	stats["movement"] = StringName(pick["id"])
	stats["motion"] = maxi(0, _param_int(params, "motion", BASE_MOTION))
	stats["pierce"] = clampi(
		_param_int(params, "pierce", int(stats["pierce"])), 0, MAX_PIERCE)
	stats["bounces"] = clampi(
		_param_int(params, "bounces", int(stats["bounces"])), 0, MAX_BOUNCES)
	stats["chain"] = clampi(
		_param_int(params, "chain", int(stats["chain"])), 0, MAX_CHAIN)
	stats["homing"] = clampf(_param_float(params, "homing", 0.0), 0.0, MAX_HOMING)
	stats["split"] = maxi(0, _param_int(params, "split", int(stats["split"])))
	stats["helix"] = maxf(0.0, _param_float(params, "helix", float(stats["helix"])))
	stats["returning"] = bool(params.get("returning", stats["returning"]))
	stats["phase"] = bool(params.get("phase", stats["phase"]))
	var speed_mult := clampf(
		_param_float(params, "speed_mult", 1.0), MIN_SPEED_MULT, MAX_SPEED_MULT)
	stats["speed"] = clampf(float(stats["speed"]) * speed_mult, MIN_SPEED, MAX_SPEED)


static func _apply_transformation(stats: Dictionary, pick: Dictionary) -> void:
	var params: Dictionary = pick["params"]
	stats["transformation"] = StringName(pick["id"])
	for raw_key: Variant in TRANSFORMATION_MULT_CAPS.keys():
		var key := String(raw_key)
		if not params.has(key):
			continue
		var bounds: Vector2 = TRANSFORMATION_MULT_CAPS[raw_key]
		var mult := clampf(_param_float(params, key, 1.0), bounds.x, bounds.y)
		match key:
			"count":
				stats["count"] = clampi(
					int(round(float(stats["count"]) * mult)), 1, MAX_COUNT)
			"speed":
				stats["speed"] = clampf(
					float(stats["speed"]) * mult, MIN_SPEED, MAX_SPEED)
			"life":
				stats["life"] = clampf(float(stats["life"]) * mult, MIN_LIFE, MAX_LIFE)
			"radius":
				stats["radius"] = clampf(
					float(stats["radius"]) * mult, 0.0, MAX_RADIUS)
			"spread":
				stats["spread"] = clampf(
					float(stats["spread"]) * mult, 0.0, MAX_SPREAD)
			"damage":
				stats["damage"] = clampf(
					float(stats["damage"]) * mult, MIN_DAMAGE, MAX_DAMAGE)


static func _sum_additive(picks: Array[Dictionary], caps: Dictionary) -> Dictionary:
	var sums: Dictionary = {}
	for raw_key: Variant in caps.keys():
		sums[String(raw_key)] = 0.0
	for pick: Dictionary in picks:
		var params: Dictionary = pick["params"]
		for raw_key: Variant in caps.keys():
			var key := String(raw_key)
			if not params.has(key):
				continue
			var value: Variant = params[key]
			if typeof(value) != TYPE_INT and typeof(value) != TYPE_FLOAT:
				continue
			sums[key] = float(sums[key]) + float(value)
	var out: Dictionary = {}
	for raw_key: Variant in caps.keys():
		var key := String(raw_key)
		var bounds: Vector2 = caps[raw_key]
		out[key] = clampf(float(sums[key]), bounds.x, bounds.y)
	return out


static func _bounded_picks(picks: Array[Dictionary], counts: Dictionary,
		ids: Array[StringName]) -> Array[Dictionary]:
	var remaining: Dictionary = {}
	for id: StringName in ids:
		remaining[id] = int(counts.get(id, 0))
	var out: Array[Dictionary] = []
	for pick: Dictionary in picks:
		var id := StringName(pick["id"])
		if int(remaining.get(id, 0)) <= 0:
			continue
		out.append(pick)
		remaining[id] = int(remaining[id]) - 1
	return out


static func _params_by_id(picks: Array[Dictionary], ids: Array[StringName],
		caps: Dictionary) -> Dictionary:
	var out: Dictionary = {}
	for id: StringName in ids:
		var owned: Array[Dictionary] = []
		for pick: Dictionary in picks:
			if StringName(pick["id"]) == id:
				owned.append(pick)
		out[id] = _sum_additive(owned, caps)
	return out


static func _bounded_ids(counts: Dictionary, limit: int) -> Array[StringName]:
	var ids: Array[StringName] = []
	for raw_id: Variant in counts.keys():
		ids.append(StringName(raw_id))
	ids.sort_custom(func(a: StringName, b: StringName) -> bool:
		var count_a := int(counts.get(a, 0))
		var count_b := int(counts.get(b, 0))
		if count_a != count_b:
			return count_a > count_b
		return String(a) < String(b)
	)
	var out: Array[StringName] = []
	for i in mini(ids.size(), limit):
		out.append(ids[i])
	out.sort_custom(func(a: StringName, b: StringName) -> bool:
		return String(a) < String(b)
	)
	return out


static func _stacks_in_order(counts: Dictionary, ids: Array[StringName]) -> Dictionary:
	var out: Dictionary = {}
	for id in ids:
		out[id] = int(counts.get(id, 0))
	return out


static func _reactions_for(elements: Array[StringName]) -> Array[StringName]:
	var found: Array[StringName] = []
	for i in elements.size():
		for j in range(i + 1, elements.size()):
			var reaction := LayerLibrary.reaction_for(elements[i], elements[j])
			if reaction == null:
				continue
			if not found.has(reaction.id):
				found.append(reaction.id)
	found.sort_custom(func(a: StringName, b: StringName) -> bool:
		return String(a) < String(b)
	)
	var out: Array[StringName] = []
	for i in mini(found.size(), MAX_REACTIONS):
		out.append(found[i])
	return out


static func _int_value(source: Dictionary, key: String, fallback: int) -> int:
	if not source.has(key):
		return fallback
	var value: Variant = source[key]
	if typeof(value) == TYPE_INT or typeof(value) == TYPE_FLOAT:
		return int(value)
	return fallback


static func _float_value(source: Dictionary, key: String, fallback: float) -> float:
	if not source.has(key):
		return fallback
	var value: Variant = source[key]
	if typeof(value) == TYPE_INT or typeof(value) == TYPE_FLOAT:
		return float(value)
	return fallback


static func _param_int(params: Dictionary, key: String, fallback: int) -> int:
	if not params.has(key):
		return fallback
	var value: Variant = params[key]
	if typeof(value) == TYPE_INT or typeof(value) == TYPE_FLOAT:
		return int(value)
	return fallback


static func _param_float(params: Dictionary, key: String, fallback: float) -> float:
	if not params.has(key):
		return fallback
	var value: Variant = params[key]
	if typeof(value) == TYPE_INT or typeof(value) == TYPE_FLOAT:
		return float(value)
	return fallback
