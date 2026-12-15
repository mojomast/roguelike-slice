extends GutTest
## FamilyComposer: picks compose by family slot, delivery and movement replace,
## element/trigger params add with caps, transformation params multiply with
## caps, and the signature keeps different builds distinguishable.

const EPSILON := 0.0001
const SCALAR_KEYS: Array[String] = [
	"signature", "delivery", "movement", "transformation",
	"pierce", "bounces", "chain", "motion",
]
const FLOAT_KEYS: Array[String] = [
	"count", "speed", "life", "radius", "spread", "damage", "homing",
]
const COLLECTION_KEYS: Array[String] = [
	"elements", "triggers", "reactions",
	"element_stacks", "trigger_stacks", "element_params", "trigger_params",
]


func _pick(family: String, id: String, params: Dictionary = {}) -> Dictionary:
	return {"family": StringName(family), "id": StringName(id), "params": params}


func _picks(entries: Array) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for raw: Variant in entries:
		if typeof(raw) != TYPE_ARRAY:
			continue
		var entry: Array = raw
		var params: Dictionary = {}
		if entry.size() > 2 and typeof(entry[2]) == TYPE_DICTIONARY:
			params = entry[2]
		out.append(_pick(String(entry[0]), String(entry[1]), params))
	return out


func _assert_same_profile(actual: Dictionary, expected: Dictionary, context: String = "") -> void:
	for key in SCALAR_KEYS:
		assert_eq(actual.get(key), expected.get(key), "%s %s" % [context, key])
	for key in FLOAT_KEYS:
		assert_almost_eq(
			float(actual.get(key)), float(expected.get(key)), EPSILON, "%s %s" % [context, key])
	for key in COLLECTION_KEYS:
		assert_eq(str(actual.get(key)), str(expected.get(key)), "%s %s" % [context, key])


func test_family_slot_composition_keeps_builds_distinct() -> void:
	var base := {
		"count": 9, "speed": 900.0, "life": 1.5, "radius": 20.0,
		"spread": 50.0, "damage": 1.2,
		"pierce": 4, "bounces": 2, "chain": 2, "homing": 6.0, "motion": 6,
	}
	var spread_burn := _picks([
		["delivery", "spread", {"count": 5, "speed": 620.0, "life": 0.9,
			"radius": 12.0, "spread": 36.0}],
		["movement", "homing", {"motion": 0, "pierce": 0, "bounces": 0,
			"chain": 0, "homing": 8.0, "speed_mult": 1.0}],
		["element", "burn", {"damage_scale": 0.8, "duration": 1.2, "chance": 0.35}],
		["element", "poison", {"damage_scale": 0.45, "duration": 2.0}],
		["trigger", "explode", {"radius": 56.0, "damage_scale": 0.7}],
	])
	var beam_shock := _picks([
		["delivery", "beam", {"count": 1, "speed": 1400.0, "life": 0.35,
			"radius": 8.0, "spread": 0.0}],
		["movement", "orbit", {"motion": 4, "pierce": 1, "bounces": 0,
			"homing": 0.0, "speed_mult": 0.8}],
		["element", "shock", {"damage_scale": 0.45, "duration": 1.5, "count": 2.0}],
		["element", "freeze", {"damage_scale": 0.3, "duration": 1.0, "chance": 0.4}],
		["trigger", "lightning", {"radius": 40.0, "damage_scale": 0.5,
			"count": 3.0, "chance": 0.25}],
		["trigger", "leech", {"damage_scale": 0.25, "duration": 1.6}],
		["transformation", "overcharge", {"damage": 1.5, "radius": 1.2, "speed": 1.25}],
	])

	var a := FamilyComposer.compose(base, spread_burn)
	assert_eq(a["delivery"], &"spread")
	assert_eq(a["count"], 5, "delivery replaces the base count instead of max-merging")
	assert_almost_eq(float(a["speed"]), 620.0, EPSILON, "delivery replaces speed, not max")
	assert_almost_eq(float(a["radius"]), 12.0, EPSILON)
	assert_almost_eq(float(a["damage"]), 1.2, EPSILON, "untouched base damage survives")
	assert_eq(a["movement"], &"homing")
	assert_eq(a["pierce"], 0, "movement replaces the base pierce")
	assert_eq(a["bounces"], 0)
	assert_eq(a["motion"], 0, "movement replaces motion bits instead of OR-ing them")
	assert_almost_eq(float(a["homing"]), 8.0, EPSILON)
	var a_elements: Array[StringName] = a["elements"]
	var a_reactions: Array[StringName] = a["reactions"]
	var a_triggers: Array[StringName] = a["triggers"]
	var a_element_params: Dictionary = a["element_params"]
	var a_trigger_params: Dictionary = a["trigger_params"]
	assert_eq(a_elements, [&"burn", &"poison"])
	assert_eq(a_reactions, [&"combust"])
	assert_eq(a_triggers, [&"explode"])
	assert_almost_eq(float(a_element_params["damage_scale"]), 1.25, EPSILON)
	assert_almost_eq(float(a_element_params["duration"]), 3.2, EPSILON)
	assert_almost_eq(float(a_trigger_params["radius"]), 56.0, EPSILON)
	assert_eq(a["signature"],
		"delivery:spread|element:burn|element:poison|movement:homing|trigger:explode")

	var b := FamilyComposer.compose(base, beam_shock)
	assert_eq(b["delivery"], &"beam")
	assert_eq(b["count"], 1)
	assert_almost_eq(float(b["speed"]), 1400.0, EPSILON)
	assert_almost_eq(float(b["life"]), 0.35, EPSILON)
	assert_eq(b["movement"], &"orbit")
	assert_eq(b["motion"], 4)
	assert_eq(b["pierce"], 1)
	assert_almost_eq(float(b["radius"]), 9.6, EPSILON, "transformation multiplies radius")
	assert_almost_eq(float(b["damage"]), 1.8, EPSILON, "transformation multiplies damage")
	assert_almost_eq(float(b["speed"]), 1400.0, EPSILON)
	assert_eq(b["transformation"], &"overcharge")
	var b_elements: Array[StringName] = b["elements"]
	var b_reactions: Array[StringName] = b["reactions"]
	var b_triggers: Array[StringName] = b["triggers"]
	assert_eq(b_elements, [&"freeze", &"shock"])
	assert_eq(b_reactions, [&"shatter"])
	assert_eq(b_triggers, [&"leech", &"lightning"])
	assert_ne(a["signature"], b["signature"])
	assert_ne(str(a["elements"]), str(b["elements"]))
	assert_ne(str(a["reactions"]), str(b["reactions"]))

	var flooded := _picks([
		["element", "burn", {"damage_scale": 1.0}],
		["element", "burn", {"damage_scale": 1.0}],
		["element", "burn", {"damage_scale": 1.0}],
		["element", "burn", {"damage_scale": 1.0}],
		["element", "burn", {"damage_scale": 1.0}],
		["element", "poison", {"damage_scale": 1.0}],
		["element", "shock", {"damage_scale": 1.0}],
		["element", "freeze", {"damage_scale": 1.0}],
		["event", "ignored", {"damage_scale": 99.0}],
		["trigger", "explode", {"radius": 100.0}],
		["trigger", "explode", {"radius": 100.0}],
		["trigger", "explode", {"radius": 100.0}],
		["trigger", "explode", {"radius": 100.0}],
		["trigger", "nova", {"radius": 100.0}],
		["trigger", "mark", {"radius": 100.0}],
		["trigger", "leech", {"radius": 100.0}],
	])
	var capped := FamilyComposer.compose({}, flooded)
	var capped_elements: Array[StringName] = capped["elements"]
	var capped_triggers: Array[StringName] = capped["triggers"]
	var capped_reactions: Array[StringName] = capped["reactions"]
	var capped_stacks: Dictionary = capped["element_stacks"]
	var capped_params: Dictionary = capped["element_params"]
	assert_eq(capped_elements.size(), FamilyComposer.MAX_ELEMENTS)
	assert_eq(capped_triggers.size(), FamilyComposer.MAX_TRIGGERS)
	assert_lte(capped_reactions.size(), FamilyComposer.MAX_REACTIONS)
	assert_eq(int(capped_stacks[&"burn"]), FamilyComposer.MAX_ELEMENT_STACKS)
	assert_almost_eq(float(capped_params["damage_scale"]), 2.5, EPSILON,
		"additive element params stop at their cap")
	assert_eq(int(capped_stacks[&"burn"]), 3, "repeated burn picks stack to the cap")


func test_composition_is_order_independent_and_deterministic() -> void:
	var picks := _picks([
		["delivery", "spread", {"count": 5, "speed": 620.0, "priority": 1.0}],
		["delivery", "beam", {"count": 1, "speed": 1400.0, "life": 0.35,
			"radius": 10.0, "priority": 5.0}],
		["movement", "orbit", {"motion": 4, "pierce": 2, "priority": 1.0}],
		["movement", "homing", {"homing": 8.0, "motion": 0, "priority": 5.0}],
		["element", "burn", {"damage_scale": 0.8, "duration": 1.2}],
		["element", "burn", {"damage_scale": 0.4, "duration": 0.6}],
		["element", "poison", {"damage_scale": 0.45, "duration": 2.0}],
		["element", "shock", {"damage_scale": 0.45, "duration": 1.5, "count": 2.0}],
		["trigger", "explode", {"radius": 56.0, "damage_scale": 0.7}],
		["trigger", "leech", {"damage_scale": 0.25, "duration": 1.6}],
		["transformation", "overcharge", {"damage": 1.5, "speed": 1.25}],
		["bogus", "nope", {"damage": 99.0}],
	])
	var expected := FamilyComposer.compose({}, picks)
	assert_eq(expected["delivery"], &"beam", "higher priority delivery wins")
	assert_eq(expected["movement"], &"homing", "higher priority movement wins")
	assert_eq(expected["transformation"], &"overcharge")
	assert_almost_eq(float(expected["speed"]), 1750.0, EPSILON)
	assert_almost_eq(float(expected["damage"]), 1.5, EPSILON)
	assert_eq(expected["signature"],
		"delivery:beam|delivery:spread|element:burn|element:burn|element:poison|" +
		"element:shock|movement:homing|movement:orbit|transformation:overcharge|" +
		"trigger:explode|trigger:leech")
	var expected_reactions: Array[StringName] = expected["reactions"]
	assert_eq(expected_reactions, [&"arctoxin", &"combust", &"plasma"])

	var reversed: Array[Dictionary] = []
	for i in range(picks.size() - 1, -1, -1):
		reversed.append(picks[i])
	_assert_same_profile(FamilyComposer.compose({}, reversed), expected, "reversed")

	var rotated: Array[Dictionary] = []
	for i in picks.size():
		rotated.append(picks[(i + 4) % picks.size()])
	_assert_same_profile(FamilyComposer.compose({}, rotated), expected, "rotated")

	var swapped: Array[Dictionary] = picks.duplicate()
	var swap_tmp := swapped[0]
	swapped[0] = swapped[8]
	swapped[8] = swap_tmp
	_assert_same_profile(FamilyComposer.compose({}, swapped), expected, "swapped")

	for i in 8:
		_assert_same_profile(
			FamilyComposer.compose({}, picks), expected, "repeat %d" % i)

	var tie_a := _picks([
		["delivery", "beam", {"count": 1, "speed": 1400.0}],
		["delivery", "spread", {"count": 5, "speed": 620.0}],
	])
	var tie_b := _picks([
		["delivery", "spread", {"count": 5, "speed": 620.0}],
		["delivery", "beam", {"count": 1, "speed": 1400.0}],
	])
	var tie_result_a := FamilyComposer.compose({}, tie_a)
	var tie_result_b := FamilyComposer.compose({}, tie_b)
	assert_eq(tie_result_a["delivery"], &"spread", "equal priority uses canonical id order")
	_assert_same_profile(tie_result_b, tie_result_a, "tie reversed")


func test_maxed_builds_do_not_converge_to_one_profile() -> void:
	var base := {
		"count": 1, "speed": 480.0, "life": 0.75,
		"radius": 10.0, "spread": 0.0, "damage": 1.0,
	}
	var element_max := {
		"damage_scale": 2.5, "duration": 4.0, "chance": 1.0,
		"count": 8.0, "radius": 160.0,
	}
	var trigger_max := {
		"damage_scale": 2.5, "duration": 4.0, "chance": 1.0,
		"count": 8.0, "radius": 160.0,
	}
	var transform_max := {
		"damage": 2.0, "speed": 1.5, "life": 1.5,
		"radius": 1.8, "spread": 2.0, "count": 2.0,
	}
	var maxed_a := _picks([
		["delivery", "spread", {"count": 5, "speed": 620.0, "life": 0.9,
			"radius": 12.0, "spread": 36.0}],
		["movement", "homing", {"motion": 0, "pierce": 4, "bounces": 0,
			"homing": 16.0, "speed_mult": 1.5}],
		["element", "burn", element_max],
		["element", "poison", element_max],
		["element", "bleed", element_max],
		["trigger", "explode", trigger_max],
		["trigger", "leech", trigger_max],
		["trigger", "lightning", trigger_max],
		["transformation", "overcharge", transform_max],
	])
	var maxed_b := _picks([
		["delivery", "beam", {"count": 1, "speed": 1400.0, "life": 0.35,
			"radius": 8.0, "spread": 0.0}],
		["movement", "orbit", {"motion": 4, "pierce": 0, "bounces": 2,
			"homing": 0.0, "speed_mult": 0.5}],
		["element", "freeze", element_max],
		["element", "shock", element_max],
		["element", "void", element_max],
		["trigger", "nova", trigger_max],
		["trigger", "mark", trigger_max],
		["trigger", "spawn", trigger_max],
		["transformation", "split_core", transform_max],
	])
	var a := FamilyComposer.compose(base, maxed_a)
	var b := FamilyComposer.compose(base, maxed_b)

	assert_eq(a["delivery"], &"spread")
	assert_eq(b["delivery"], &"beam")
	assert_eq(a["movement"], &"homing")
	assert_eq(b["movement"], &"orbit")
	assert_eq(a["transformation"], &"overcharge")
	assert_eq(b["transformation"], &"split_core")

	var a_elements: Array[StringName] = a["elements"]
	var b_elements: Array[StringName] = b["elements"]
	var a_triggers: Array[StringName] = a["triggers"]
	var b_triggers: Array[StringName] = b["triggers"]
	var a_reactions: Array[StringName] = a["reactions"]
	var b_reactions: Array[StringName] = b["reactions"]
	var a_element_params: Dictionary = a["element_params"]
	var b_element_params: Dictionary = b["element_params"]
	assert_eq(a_elements.size(), FamilyComposer.MAX_ELEMENTS)
	assert_eq(b_elements.size(), FamilyComposer.MAX_ELEMENTS)
	assert_eq(a_triggers.size(), FamilyComposer.MAX_TRIGGERS)
	assert_eq(b_triggers.size(), FamilyComposer.MAX_TRIGGERS)
	assert_almost_eq(float(a_element_params["damage_scale"]), 2.5, EPSILON)
	assert_almost_eq(float(b_element_params["damage_scale"]), 2.5, EPSILON)
	assert_ne(a["signature"], b["signature"])
	assert_ne(str(a_elements), str(b_elements))
	assert_ne(str(a_reactions), str(b_reactions))
	assert_ne(str(a_triggers), str(b_triggers))

	var compared: Array[String] = [
		"delivery", "movement", "transformation",
		"count", "speed", "life", "radius", "spread", "damage",
		"pierce", "bounces", "chain", "homing", "motion",
		"elements", "triggers", "reactions",
	]
	var differing: Array[String] = []
	for key in compared:
		if str(a.get(key)) != str(b.get(key)):
			differing.append(key)
	assert_gte(differing.size(), 2, "maxed builds still differ in several behavioural fields")
	assert_has(differing, "delivery")
	assert_has(differing, "movement")
	assert_has(differing, "count")
	assert_has(differing, "speed")
	assert_has(differing, "elements")
	assert_has(differing, "reactions")

	assert_eq(a["count"], 10, "count multiplier applies to the composed delivery count")
	assert_eq(b["count"], 2)
	assert_almost_eq(float(a["speed"]), 1395.0, EPSILON)
	assert_almost_eq(float(b["speed"]), 1050.0, EPSILON)
	assert_almost_eq(float(a["radius"]), 21.6, EPSILON)
	assert_almost_eq(float(b["radius"]), 14.4, EPSILON)
	assert_eq(a["motion"], 0)
	assert_eq(b["motion"], 4)
