extends GutTest
## MOD-L1 contract tests: six data-only neon sector modifiers that reuse the
## existing RuleSet keys. They add no rule keys and no code, only data.

const SYNTHWAVE: ModifierDef = preload("res://data/modifiers/synthwave.tres")
const LASER_GRID: ModifierDef = preload("res://data/modifiers/laser_grid.tres")
const CHROME_RUSH: ModifierDef = preload("res://data/modifiers/chrome_rush.tres")
const ARCADE_MODE: ModifierDef = preload("res://data/modifiers/arcade_mode.tres")
const PULSE_DRIVE: ModifierDef = preload("res://data/modifiers/pulse_drive.tres")
const NEON_HAZE: ModifierDef = preload("res://data/modifiers/neon_haze.tres")

const NEW_IDS := [&"synthwave", &"laser_grid", &"chrome_rush",
	&"arcade_mode", &"pulse_drive", &"neon_haze"]

const NEW_DEFS := [SYNTHWAVE, LASER_GRID, CHROME_RUSH, ARCADE_MODE, PULSE_DRIVE, NEON_HAZE]


func test_new_modifier_ids_are_unique_and_loadable() -> void:
	var shipped := {}
	for def in ModifierDef.load_all():
		shipped[def.id] = def
	var seen := {}
	for i in NEW_DEFS.size():
		var def: ModifierDef = NEW_DEFS[i]
		var id: StringName = NEW_IDS[i]
		assert_ne(def.id, &"", "new modifier has an id")
		assert_eq(def.id, id, "new modifier resource matches its shipped id")
		assert_false(seen.has(def.id), "new modifier id %s is unique among the new six" % def.id)
		seen[def.id] = def
		assert_true(shipped.has(def.id), "shipped modifier %s loads from data/modifiers" % def.id)
		assert_eq(shipped.get(def.id), def, "the loaded %s resource is the shipped one" % def.id)
	for id_any in NEW_IDS:
		var id: StringName = id_any
		assert_true(shipped.has(id), "new modifier %s is in the shipped set" % id)


func test_new_modifiers_use_only_known_rule_keys() -> void:
	for def in NEW_DEFS:
		assert_gt(def.effects.size(), 0, "%s changes at least one rule" % def.id)
		assert_true(def.effects.has("score_mult"), "%s has a score multiplier" % def.id)
		assert_gt(float(def.effects.get("score_mult", 0.0)), 0.0,
			"%s has a positive score multiplier" % def.id)
		for key_any in def.effects.keys():
			var key := String(key_any)
			assert_true(RuleSet.DEFAULTS.has(key),
				"%s uses existing rule key %s" % [def.id, key])
		var score := float(def.effects.get("score_mult", 0.0))
		if score > 1.0:
			assert_true(_has_cost(def),
				"%s scores above x1.0 only because it is net harder" % def.id)
		else:
			assert_true(_has_benefit(def),
				"%s pays for its lower score with a real benefit" % def.id)


func test_new_modifiers_have_text_and_colour() -> void:
	for def in NEW_DEFS:
		var label := String(def.id)
		assert_false(def.display_name.is_empty(), "%s has a display name" % label)
		assert_false(def.description.is_empty(), "%s has a description" % label)
		assert_true(def.description.contains("·"),
			"%s description uses the 'Effect  ·  Score xN' style" % label)
		assert_true(def.description.contains("Score x"),
			"%s description names its score multiplier" % label)
		assert_almost_eq(def.color.a, 1.0, 0.001, "%s colour is opaque" % label)
		var total: float = def.color.r + def.color.g + def.color.b
		assert_gt(total, 0.0, "%s colour is not pure black" % label)


## Which way each key helps the player. A trade-off needs one effect that helps
## and one that hurts, so the score multiplier matches the real risk.
const HELPFUL_WHEN_UP := ["laser_width_mult", "shot_bounces", "speed_bonus",
	"shield_hits", "capsule_drop_bonus", "capsule_magnet", "fire_rate_mult", "damage_mult"]
const HELPFUL_WHEN_DOWN := ["bullet_speed_mult", "rank_rate", "hitbox_mult"]


func _has_benefit(def: ModifierDef) -> bool:
	for key_any in def.effects.keys():
		var key := String(key_any)
		if key == "score_mult":
			continue
		var value := float(def.effects[key])
		if key in HELPFUL_WHEN_UP and value > _default(key):
			return true
		if key in HELPFUL_WHEN_DOWN and value < _default(key):
			return true
	return false


func _has_cost(def: ModifierDef) -> bool:
	for key_any in def.effects.keys():
		var key := String(key_any)
		if key == "score_mult":
			continue
		var value := float(def.effects[key])
		if key in HELPFUL_WHEN_UP and value < _default(key):
			return true
		if key in HELPFUL_WHEN_DOWN and value > _default(key):
			return true
	return false


func _default(key: String) -> float:
	return float(RuleSet.DEFAULTS.get(key, 0.0))
