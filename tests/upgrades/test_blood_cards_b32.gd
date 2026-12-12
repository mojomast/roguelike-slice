extends GutTest
## UPG-10: two data-only blood cards built from existing rule keys.

const CARD_IDS := [&"transfusion", &"blood_rush"]


func _reg() -> UpgradeRegistry:
	return UpgradeRegistry.load_dir()


func test_b32_cards_load_and_validate() -> void:
	var reg := _reg()
	for id: StringName in CARD_IDS:
		var def := reg.get_def(id)
		assert_not_null(def, "%s loads from data/upgrades" % id)
		if def == null:
			continue
		assert_eq(def.id, id, "%s id matches its file" % id)
		assert_ne(def.display_name, "", "%s has a display name" % id)
		assert_ne(def.description, "", "%s has a description" % id)
		assert_ne(def.glyph, "", "%s has a glyph" % id)
		assert_true(def.rarity_name() in ["Common", "Uncommon", "Rare"],
			"%s uses a valid rarity" % id)
		assert_gt(def.effects.size(), 0, "%s bends at least one rule" % id)
		assert_false("weapon" in def.tags, "%s is not weapon-tagged" % id)


func test_transfusion_uses_existing_rule_keys() -> void:
	var def := _reg().get_def(&"transfusion")
	assert_not_null(def, "transfusion loads from data/upgrades")
	if def == null:
		return
	var expected := ["shield_hits", "damage_mult"]
	for key: String in expected:
		assert_true(RuleSet.DEFAULTS.has(key), "transfusion uses existing rule %s" % key)
		assert_true(def.effects.has(key), "transfusion declares rule %s" % key)
	for key in def.effects:
		assert_true(RuleSet.DEFAULTS.has(key), "transfusion uses existing rule %s" % key)


func test_blood_rush_uses_existing_rule_keys() -> void:
	var def := _reg().get_def(&"blood_rush")
	assert_not_null(def, "blood_rush loads from data/upgrades")
	if def == null:
		return
	var expected := ["speed_bonus", "fire_rate_mult"]
	for key: String in expected:
		assert_true(RuleSet.DEFAULTS.has(key), "blood_rush uses existing rule %s" % key)
		assert_true(def.effects.has(key), "blood_rush declares rule %s" % key)
	for key in def.effects:
		assert_true(RuleSet.DEFAULTS.has(key), "blood_rush uses existing rule %s" % key)
