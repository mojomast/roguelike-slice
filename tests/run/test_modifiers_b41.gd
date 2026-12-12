extends GutTest
## RUN-9 contract tests: two data-only "clotting" sector modifiers that reuse
## the existing RuleSet keys. They add no rule keys and no code, only data.

const CLOTTING_TIME: ModifierDef = preload("res://data/modifiers/clotting_time.tres")
const BLOODLUST: ModifierDef = preload("res://data/modifiers/bloodlust.tres")

const CLOTTING_TIME_ID := &"clotting_time"
const BLOODLUST_ID := &"bloodlust"


func test_b41_modifiers_load_and_validate() -> void:
	var shipped := {}
	var ids := {}
	for def in ModifierDef.load_all():
		shipped[def.id] = def
		ids[def.id] = true
	for id_any in [CLOTTING_TIME_ID, BLOODLUST_ID]:
		var id: StringName = id_any
		assert_true(shipped.has(id), "shipped modifier %s loads from data/modifiers" % id)
	assert_eq(shipped[CLOTTING_TIME_ID], CLOTTING_TIME,
		"the loaded clotting time resource is the shipped one")
	assert_eq(shipped[BLOODLUST_ID], BLOODLUST,
		"the loaded bloodlust resource is the shipped one")
	for def in [CLOTTING_TIME, BLOODLUST]:
		var label := String(def.id)
		assert_ne(def.id, &"", "modifier has an id")
		assert_false(def.display_name.is_empty(), "%s has a display name" % label)
		assert_false(def.description.is_empty(), "%s has a description" % label)
		assert_gt(def.effects.size(), 0, "%s changes at least one rule" % label)
		assert_gt(def.color.r, def.color.g, "%s is red-tinted" % label)
		assert_gt(def.color.r, def.color.b, "%s is red-tinted" % label)


func test_clotting_time_uses_existing_rule_keys() -> void:
	_assert_uses_only_existing_keys(CLOTTING_TIME)
	var bullet_speed := float(CLOTTING_TIME.effects.get("bullet_speed_mult", 1.0))
	var fire_rate := float(CLOTTING_TIME.effects.get("fire_rate_mult", 1.0))
	var score := float(CLOTTING_TIME.effects.get("score_mult", 0.0))
	assert_lt(bullet_speed, 1.0, "clotting time slows enemy bullets")
	assert_lt(fire_rate, 1.0, "clotting time slows player fire")
	assert_between(score, 1.05, 1.15, "clotting time scores around x1.1")


func test_bloodlust_uses_existing_rule_keys() -> void:
	_assert_uses_only_existing_keys(BLOODLUST)
	var rank_rate := float(BLOODLUST.effects.get("rank_rate", 1.0))
	var hitbox := float(BLOODLUST.effects.get("hitbox_mult", 1.0))
	var score := float(BLOODLUST.effects.get("score_mult", 0.0))
	assert_gt(rank_rate, 1.0, "bloodlust feeds rank faster")
	assert_gt(hitbox, 1.0, "bloodlust makes the ship easier to hit")
	assert_between(score, 1.3, 1.4, "bloodlust scores around x1.35")


func _assert_uses_only_existing_keys(def: ModifierDef) -> void:
	assert_gt(def.effects.size(), 0, "%s has effects to validate" % def.id)
	for key_any in def.effects.keys():
		var key := String(key_any)
		assert_true(RuleSet.DEFAULTS.has(key),
			"%s uses existing rule key %s" % [def.id, key])
