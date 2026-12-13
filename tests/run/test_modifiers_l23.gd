extends GutTest
## MOD-L23 contract tests: six data-only sector modifiers, three hard-surface
## flavoured (rivets, bulkheads, hazard stripes) and three blood flavoured
## (clots, plasma, marrow). They add no rule keys and no code, only data.

const RIVET_STORM: ModifierDef = preload("res://data/modifiers/rivet_storm.tres")
const BULKHEAD: ModifierDef = preload("res://data/modifiers/bulkhead.tres")
const HAZARD_LIGHTS: ModifierDef = preload("res://data/modifiers/hazard_lights.tres")
const CLOT_WALL: ModifierDef = preload("res://data/modifiers/clot_wall.tres")
const PLASMA_FLOOD: ModifierDef = preload("res://data/modifiers/plasma_flood.tres")
const MARROW_DRAIN: ModifierDef = preload("res://data/modifiers/marrow_drain.tres")

const NEW_MODIFIERS := [RIVET_STORM, BULKHEAD, HAZARD_LIGHTS,
	CLOT_WALL, PLASMA_FLOOD, MARROW_DRAIN]

const EXPECTED_IDS := [
	&"rivet_storm", &"bulkhead", &"hazard_lights",
	&"clot_wall", &"plasma_flood", &"marrow_drain",
]


func test_new_modifier_ids_are_unique_and_loadable() -> void:
	var shipped := {}
	for def in ModifierDef.load_all():
		assert_false(shipped.has(def.id), "modifier id %s is unique" % def.id)
		shipped[def.id] = def
	for id_any in EXPECTED_IDS:
		var id: StringName = id_any
		assert_true(shipped.has(id), "shipped modifier %s loads from data/modifiers" % id)
	var new_by_id := {}
	for def in NEW_MODIFIERS:
		assert_ne(def.id, &"", "modifier has an id")
		assert_eq(shipped.get(def.id, null), def,
			"the loaded %s resource is the shipped one" % def.id)
		new_by_id[def.id] = def
	assert_eq(new_by_id.size(), NEW_MODIFIERS.size(),
		"the six new modifiers do not share ids with each other")


func test_new_modifiers_use_only_known_rule_keys() -> void:
	for def in NEW_MODIFIERS:
		var label := String(def.id)
		assert_gt(def.effects.size(), 1, "%s has a benefit and a cost" % label)
		for key_any in def.effects.keys():
			var key := String(key_any)
			assert_true(RuleSet.DEFAULTS.has(key),
				"%s uses existing rule key %s" % [label, key])


func test_new_modifiers_have_text_and_colour() -> void:
	for def in NEW_MODIFIERS:
		var label := String(def.id)
		assert_false(def.display_name.is_empty(), "%s has a display name" % label)
		assert_false(def.description.is_empty(), "%s has a description" % label)
		assert_true(def.description.contains("  ·  Score x"),
			"%s uses the 'Effect  ·  Score xN' description style" % label)
		assert_gt(def.color.a, 0.0, "%s has a visible colour" % label)
		assert_ne(def.color, Color(0.45, 0.85, 1.0),
			"%s overrides the default modifier colour" % label)
		var score := float(def.effects.get("score_mult", 1.0))
		assert_true(score >= 1.0,
			"%s never pays less than the base score" % label)
