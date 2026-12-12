extends GutTest
## RUN-8 contract tests: two data-only sector modifiers ("Anemia" and "Frenzy")
## that reuse the existing RuleSet keys. They add no rule keys and no code.


const ANEMIA: ModifierDef = preload("res://data/modifiers/anemia.tres")
const FRENZY: ModifierDef = preload("res://data/modifiers/frenzy.tres")

const ANEMIA_ID := &"anemia"
const FRENZY_ID := &"frenzy"


func test_b39_modifiers_load_and_validate() -> void:
	var shipped := {}
	for def in ModifierDef.load_all():
		shipped[def.id] = def
	for id_any in [ANEMIA_ID, FRENZY_ID]:
		var id: StringName = id_any
		assert_true(shipped.has(id), "shipped modifier %s loads from data/modifiers" % id)
	assert_eq(shipped[ANEMIA_ID], ANEMIA,
		"the loaded anemia resource is the shipped one")
	assert_eq(shipped[FRENZY_ID], FRENZY,
		"the loaded frenzy resource is the shipped one")
	for def in [ANEMIA, FRENZY]:
		var label := String(def.id)
		assert_ne(def.id, &"", "modifier has an id")
		assert_false(def.display_name.is_empty(), "%s has a display name" % label)
		assert_false(def.description.is_empty(), "%s has a description" % label)
		assert_gt(def.effects.size(), 0, "%s changes at least one rule" % label)


func test_anemia_uses_existing_rule_keys() -> void:
	_assert_uses_only_existing_keys(ANEMIA)
	var drop_bonus := float(ANEMIA.effects.get("capsule_drop_bonus", 0.0))
	var score := float(ANEMIA.effects.get("score_mult", 0.0))
	assert_lt(drop_bonus, 0.0, "anemia drops fewer capsules")
	assert_between(score, 1.2, 1.3, "anemia scores around x1.25")


func test_frenzy_uses_existing_rule_keys() -> void:
	_assert_uses_only_existing_keys(FRENZY)
	var fire_rate := float(FRENZY.effects.get("fire_rate_mult", 1.0))
	var bullet_speed := float(FRENZY.effects.get("bullet_speed_mult", 1.0))
	var score := float(FRENZY.effects.get("score_mult", 0.0))
	assert_gt(fire_rate, 1.0, "frenzy speeds up player fire")
	assert_gt(bullet_speed, 1.0, "frenzy speeds up enemy bullets")
	assert_between(score, 1.25, 1.35, "frenzy scores around x1.3")


func _assert_uses_only_existing_keys(def: ModifierDef) -> void:
	assert_gt(def.effects.size(), 0, "%s has effects to validate" % def.id)
	for key_any in def.effects.keys():
		var key := String(key_any)
		assert_true(RuleSet.DEFAULTS.has(key),
			"%s uses existing rule key %s" % [def.id, key])
