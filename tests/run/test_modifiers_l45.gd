extends GutTest
## MOD-L45 contract tests: six data-only sector modifiers (three toon, three
## biomech) that reuse only existing RuleSet keys. They add no code and no keys.

const INK_RUSH: ModifierDef = preload("res://data/modifiers/ink_rush.tres")
const CEL_SHADE: ModifierDef = preload("res://data/modifiers/cel_shade.tres")
const COMIC_PANIC: ModifierDef = preload("res://data/modifiers/comic_panic.tres")
const HIVE_MIND: ModifierDef = preload("res://data/modifiers/hive_mind.tres")
const FORGE_HEAT: ModifierDef = preload("res://data/modifiers/forge_heat.tres")
const STEAM_PRESSURE: ModifierDef = preload("res://data/modifiers/steam_pressure.tres")

const NEW_IDS := [&"ink_rush", &"cel_shade", &"comic_panic",
	&"hive_mind", &"forge_heat", &"steam_pressure"]
const NEW_DEFS := [INK_RUSH, CEL_SHADE, COMIC_PANIC,
	HIVE_MIND, FORGE_HEAT, STEAM_PRESSURE]

## Benefit keys must move up, cost keys must move down (or up for the hitbox).
const BENEFIT_KEYS := ["fire_rate_mult", "damage_mult", "shield_hits",
	"speed_bonus", "capsule_drop_bonus"]
const COST_KEYS := ["damage_mult", "hitbox_mult", "rank_rate",
	"bullet_speed_mult", "fire_rate_mult"]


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
		assert_gt(score, 1.0, "%s is net harder and so scores above x1.0" % def.id)
		assert_true(_has_benefit(def), "%s pairs a real benefit" % def.id)
		assert_true(_has_cost(def), "%s pairs a real cost" % def.id)


func test_new_modifiers_have_text_and_colour() -> void:
	for def in NEW_DEFS:
		var label := String(def.id)
		assert_ne(def.id, &"", "modifier has an id")
		assert_false(def.display_name.is_empty(), "%s has a display name" % label)
		assert_false(def.description.is_empty(), "%s has a description" % label)
		assert_true(def.description.contains("Score x"),
			"%s keeps the Effect  ·  Score xN style" % label)
		assert_gt(def.color.a, 0.0, "%s has a visible colour" % label)


func _has_benefit(def: ModifierDef) -> bool:
	for key in BENEFIT_KEYS:
		if def.effects.has(key) and _improves(String(key), float(def.effects[key])):
			return true
	return false


func _has_cost(def: ModifierDef) -> bool:
	for key in COST_KEYS:
		if def.effects.has(key) and _hurts(String(key), float(def.effects[key])):
			return true
	return false


func _improves(key: String, value: float) -> bool:
	if key == "shield_hits" or key == "speed_bonus" or key == "capsule_drop_bonus":
		return value > 0.0
	return value > 1.0


func _hurts(key: String, value: float) -> bool:
	if key == "hitbox_mult" or key == "bullet_speed_mult" or key == "rank_rate":
		return value > 1.0
	return value < 1.0
