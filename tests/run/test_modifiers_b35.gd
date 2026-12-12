extends GutTest
## RUN-7 contract tests: two data-only sector modifiers that reuse the existing
## RuleSet keys. They add no rule keys and no code, only data.

const GLASS_CANNON: ModifierDef = preload("res://data/modifiers/glass_cannon.tres")
const OVERTIME: ModifierDef = preload("res://data/modifiers/overtime.tres")

const GLASS_CANNON_ID := &"glass_cannon"
const OVERTIME_ID := &"overtime"


func test_b35_modifiers_load_and_validate() -> void:
	var shipped := {}
	for def in ModifierDef.load_all():
		shipped[def.id] = def
	for id_any in [GLASS_CANNON_ID, OVERTIME_ID]:
		var id: StringName = id_any
		assert_true(shipped.has(id), "shipped modifier %s loads from data/modifiers" % id)
	assert_eq(shipped[GLASS_CANNON_ID], GLASS_CANNON,
		"the loaded glass cannon resource is the shipped one")
	assert_eq(shipped[OVERTIME_ID], OVERTIME,
		"the loaded overtime resource is the shipped one")
	for def in [GLASS_CANNON, OVERTIME]:
		var label := String(def.id)
		assert_ne(def.id, &"", "modifier has an id")
		assert_false(def.display_name.is_empty(), "%s has a display name" % label)
		assert_false(def.description.is_empty(), "%s has a description" % label)
		assert_gt(def.effects.size(), 0, "%s changes at least one rule" % label)


func test_glass_cannon_uses_existing_rule_keys() -> void:
	_assert_uses_only_existing_keys(GLASS_CANNON)
	var damage := float(GLASS_CANNON.effects.get("damage_mult", 1.0))
	var hitbox := float(GLASS_CANNON.effects.get("hitbox_mult", 1.0))
	var score := float(GLASS_CANNON.effects.get("score_mult", 0.0))
	assert_gt(damage, 1.0, "glass cannon hits harder")
	assert_gt(hitbox, 1.0, "glass cannon is easier to hit (weaker defence)")
	assert_between(score, 1.2, 1.3, "glass cannon scores around x1.25")


func test_overtime_uses_existing_rule_keys() -> void:
	_assert_uses_only_existing_keys(OVERTIME)
	var rank_rate := float(OVERTIME.effects.get("rank_rate", 1.0))
	var score := float(OVERTIME.effects.get("score_mult", 0.0))
	assert_gt(rank_rate, 1.0, "overtime grows rank faster")
	assert_between(score, 1.25, 1.35, "overtime scores around x1.3")


func _assert_uses_only_existing_keys(def: ModifierDef) -> void:
	assert_gt(def.effects.size(), 0, "%s has effects to validate" % def.id)
	for key_any in def.effects.keys():
		var key := String(key_any)
		assert_true(RuleSet.DEFAULTS.has(key),
			"%s uses existing rule key %s" % [def.id, key])
