extends GutTest
## UPG-12: two data-only blood cards built from existing rule keys.

const CARD_IDS := [&"hemoglobin", &"vasodilator"]


func _reg() -> UpgradeRegistry:
	return UpgradeRegistry.load_dir()


func test_b38_cards_load_and_validate() -> void:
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


func test_hemoglobin_uses_existing_rule_keys() -> void:
	var def := _reg().get_def(&"hemoglobin")
	assert_not_null(def, "hemoglobin loads from data/upgrades")
	if def == null:
		return
	assert_eq(def.rarity_name(), "Common", "hemoglobin is common")
	var expected := ["capsule_magnet", "capsule_drop_bonus"]
	for key: String in expected:
		assert_true(RuleSet.DEFAULTS.has(key), "hemoglobin uses existing rule %s" % key)
		assert_true(def.effects.has(key), "hemoglobin declares rule %s" % key)
	for key in def.effects:
		assert_true(RuleSet.DEFAULTS.has(key), "hemoglobin uses existing rule %s" % key)


func test_vasodilator_uses_existing_rule_keys() -> void:
	var def := _reg().get_def(&"vasodilator")
	assert_not_null(def, "vasodilator loads from data/upgrades")
	if def == null:
		return
	assert_eq(def.rarity_name(), "Uncommon", "vasodilator is uncommon")
	var expected := ["fire_rate_mult", "speed_bonus", "damage_mult"]
	for key: String in expected:
		assert_true(RuleSet.DEFAULTS.has(key), "vasodilator uses existing rule %s" % key)
		assert_true(def.effects.has(key), "vasodilator declares rule %s" % key)
	for key in def.effects:
		assert_true(RuleSet.DEFAULTS.has(key), "vasodilator uses existing rule %s" % key)
