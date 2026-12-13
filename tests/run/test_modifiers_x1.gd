extends GutTest
## MOD-X1 contract tests: six generic, theme-neutral sector modifiers that reuse
## the existing RuleSet keys. They add no rule keys and no code, only data.

const FAST_FORWARD: ModifierDef = preload("res://data/modifiers/fast_forward.tres")
const SLOW_AND_HEAVY: ModifierDef = preload("res://data/modifiers/slow_and_heavy.tres")
const PURIST: ModifierDef = preload("res://data/modifiers/purist.tres")
const TITAN_HUNT: ModifierDef = preload("res://data/modifiers/titan_hunt.tres")
const TIGHT_SPREADS: ModifierDef = preload("res://data/modifiers/tight_spreads.tres")
const LUCKY_STREAK: ModifierDef = preload("res://data/modifiers/lucky_streak.tres")

const NEW_DEFS: Array[ModifierDef] = [
	FAST_FORWARD, SLOW_AND_HEAVY, PURIST, TITAN_HUNT, TIGHT_SPREADS, LUCKY_STREAK,
]
const NEW_IDS: Array[StringName] = [
	&"fast_forward", &"slow_and_heavy", &"purist", &"titan_hunt",
	&"tight_spreads", &"lucky_streak",
]


func test_new_modifier_ids_are_unique_and_loadable() -> void:
	var shipped := {}
	var seen := {}
	for def in ModifierDef.load_all():
		assert_false(seen.has(def.id), "shipped modifier id %s is unique" % def.id)
		seen[def.id] = true
		shipped[def.id] = def
	for i in NEW_IDS.size():
		var id: StringName = NEW_IDS[i]
		assert_ne(id, &"", "new modifier has a non-empty id")
		assert_true(shipped.has(id), "shipped modifier %s loads from data/modifiers" % id)
		assert_eq(shipped[id], NEW_DEFS[i],
			"the loaded %s resource is the shipped one" % id)


func test_new_modifiers_use_only_known_rule_keys() -> void:
	for def in NEW_DEFS:
		assert_gt(def.effects.size(), 0, "%s changes at least one rule" % def.id)
		for key_any in def.effects.keys():
			var key := String(key_any)
			assert_true(RuleSet.DEFAULTS.has(key),
				"%s uses existing rule key %s" % [def.id, key])


func test_new_modifiers_have_text_and_colour() -> void:
	var colours := {}
	for def in NEW_DEFS:
		var label := String(def.id)
		assert_false(def.display_name.is_empty(), "%s has a display name" % label)
		assert_false(def.description.is_empty(), "%s has a description" % label)
		assert_string_contains(def.description, "·",
			"%s description uses the separator style" % label)
		assert_string_contains(def.description, "Score x",
			"%s description states its score multiplier" % label)
		assert_gt(def.color.a, 0.0, "%s has a visible colour" % label)
		assert_false(colours.has(def.color), "%s has its own colour" % label)
		colours[def.color] = true
