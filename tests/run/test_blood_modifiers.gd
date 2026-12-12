extends GutTest
## RUN-6 contract tests: two data-only "blood" sector modifiers that reuse the
## existing RuleSet keys. They add no rule keys and no code, only data.

const HEMORRHAGE: ModifierDef = preload("res://data/modifiers/hemorrhage.tres")
const THICK_BLOOD: ModifierDef = preload("res://data/modifiers/thick_blood.tres")

const HEMORRHAGE_ID := &"hemorrhage"
const THICK_BLOOD_ID := &"thick_blood"


func test_blood_modifiers_load_and_validate() -> void:
	var shipped := {}
	for def in ModifierDef.load_all():
		shipped[def.id] = def
	for id_any in [HEMORRHAGE_ID, THICK_BLOOD_ID]:
		var id: StringName = id_any
		assert_true(shipped.has(id), "shipped modifier %s loads from data/modifiers" % id)
	assert_eq(shipped[HEMORRHAGE_ID], HEMORRHAGE,
		"the loaded hemorrhage resource is the shipped one")
	assert_eq(shipped[THICK_BLOOD_ID], THICK_BLOOD,
		"the loaded thick blood resource is the shipped one")
	for def in [HEMORRHAGE, THICK_BLOOD]:
		var label := String(def.id)
		assert_ne(def.id, &"", "modifier has an id")
		assert_false(def.display_name.is_empty(), "%s has a display name" % label)
		assert_false(def.description.is_empty(), "%s has a description" % label)
		assert_gt(def.effects.size(), 0, "%s changes at least one rule" % label)
		assert_gt(def.color.r, def.color.g, "%s is red-tinted" % label)
		assert_gt(def.color.r, def.color.b, "%s is red-tinted" % label)


func test_hemorrhage_uses_existing_rule_keys() -> void:
	_assert_uses_only_existing_keys(HEMORRHAGE)
	var bullet_speed := float(HEMORRHAGE.effects.get("bullet_speed_mult", 0.0))
	var score := float(HEMORRHAGE.effects.get("score_mult", 0.0))
	assert_gt(bullet_speed, 1.0, "hemorrhage makes enemy fire more aggressive")
	assert_between(score, 1.25, 1.35, "hemorrhage scores around x1.3")


func test_thick_blood_uses_existing_rule_keys() -> void:
	_assert_uses_only_existing_keys(THICK_BLOOD)
	var bullet_speed := float(THICK_BLOOD.effects.get("bullet_speed_mult", 1.0))
	var damage := float(THICK_BLOOD.effects.get("damage_mult", 1.0))
	var score := float(THICK_BLOOD.effects.get("score_mult", 0.0))
	assert_lt(bullet_speed, 1.0, "thick blood slows enemy bullets")
	assert_lt(damage, 1.0, "thick blood makes enemies take more punishment")
	assert_between(score, 1.15, 1.25, "thick blood scores around x1.2")


func _assert_uses_only_existing_keys(def: ModifierDef) -> void:
	assert_gt(def.effects.size(), 0, "%s has effects to validate" % def.id)
	for key_any in def.effects.keys():
		var key := String(key_any)
		assert_true(RuleSet.DEFAULTS.has(key),
			"%s uses existing rule key %s" % [def.id, key])
