extends GutTest
## MOD-X2 contract tests: six generic data-only sector modifiers that reuse
## only existing RuleSet keys. They add no code, no rule keys and no assets.

const LONG_HAUL: ModifierDef = preload("res://data/modifiers/long_haul.tres")
const SPRINT: ModifierDef = preload("res://data/modifiers/sprint.tres")
const FRAGILE_FORTUNE: ModifierDef = preload("res://data/modifiers/fragile_fortune.tres")
const SWARM_SEASON: ModifierDef = preload("res://data/modifiers/swarm_season.tres")
const SHIELD_TAX: ModifierDef = preload("res://data/modifiers/shield_tax.tres")
const GRUDGE_MATCH: ModifierDef = preload("res://data/modifiers/grudge_match.tres")

const NEW_IDS := [&"long_haul", &"sprint", &"fragile_fortune",
	&"swarm_season", &"shield_tax", &"grudge_match"]
const NEW_DEFS := [LONG_HAUL, SPRINT, FRAGILE_FORTUNE,
	SWARM_SEASON, SHIELD_TAX, GRUDGE_MATCH]


func test_new_modifier_ids_are_unique_and_loadable() -> void:
	var shipped := {}
	var ids := {}
	for def in ModifierDef.load_all():
		shipped[def.id] = def
		ids[def.id] = true
	assert_eq(ids.size(), shipped.size(), "every shipped modifier id is unique")
	for id_any in NEW_IDS:
		var id: StringName = id_any
		assert_true(shipped.has(id), "shipped modifier %s loads from data/modifiers" % id)
	for i in NEW_IDS.size():
		assert_eq(shipped[NEW_IDS[i]], NEW_DEFS[i],
			"the loaded %s resource is the shipped one" % NEW_IDS[i])
	assert_eq(NEW_DEFS.size(), NEW_IDS.size(), "one def is pinned per new id")


func test_new_modifiers_use_only_known_rule_keys() -> void:
	for def in NEW_DEFS:
		assert_gt(def.effects.size(), 0, "%s has effects to validate" % def.id)
		for key_any in def.effects.keys():
			var key := String(key_any)
			assert_true(RuleSet.DEFAULTS.has(key),
				"%s uses existing rule key %s" % [def.id, key])
		var score := float(def.effects.get("score_mult", 0.0))
		if score > 1.0:
			assert_true(_has_cost(def),
				"%s scores above x1.0 only because it is net harder" % def.id)
		assert_true(_has_benefit(def), "%s pairs a real benefit" % def.id)
		assert_true(_has_cost(def), "%s pairs a real cost" % def.id)


func test_new_modifiers_have_text_and_colour() -> void:
	for def in NEW_DEFS:
		var label := String(def.id)
		assert_ne(def.id, &"", "modifier has an id")
		assert_false(def.display_name.is_empty(), "%s has a display name" % label)
		assert_false(def.description.is_empty(), "%s has a description" % label)
		assert_true(def.description.contains("  ·  Score x"),
			"%s keeps the Effect  ·  Score xN style" % label)
		assert_gt(def.color.a, 0.0, "%s has a visible colour" % label)


func _has_benefit(def: ModifierDef) -> bool:
	var score := float(def.effects.get("score_mult", 1.0))
	if score > 1.0:
		return true
	for key in ["fire_rate_mult", "damage_mult"]:
		if def.effects.has(key) and float(def.effects[key]) > 1.0:
			return true
	for key in ["rank_rate", "bullet_speed_mult"]:
		if def.effects.has(key) and float(def.effects[key]) < 1.0:
			return true
	for key in ["capsule_drop_bonus", "speed_bonus", "shield_hits"]:
		if def.effects.has(key) and float(def.effects[key]) > 0.0:
			return true
	return false


func _has_cost(def: ModifierDef) -> bool:
	var score := float(def.effects.get("score_mult", 1.0))
	if score < 1.0:
		return true
	for key in ["damage_mult", "fire_rate_mult"]:
		if def.effects.has(key) and float(def.effects[key]) < 1.0:
			return true
	for key in ["rank_rate", "bullet_speed_mult", "hitbox_mult"]:
		if def.effects.has(key) and float(def.effects[key]) > 1.0:
			return true
	for key in ["capsule_drop_bonus", "speed_bonus", "shield_hits"]:
		if def.effects.has(key) and float(def.effects[key]) < 0.0:
			return true
	return false
