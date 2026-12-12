extends GutTest
## UPG-13: two data-only blood cards built from existing rule keys.

const CARD_IDS := [&"platelet_plating", &"hemostasis"]


func _reg() -> UpgradeRegistry:
	return UpgradeRegistry.load_dir()


func test_b41_cards_load_and_validate() -> void:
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
	assert_eq(_reg().get_def(&"platelet_plating").rarity_name(), "Uncommon",
		"platelet_plating is an Uncommon card")
	assert_eq(_reg().get_def(&"hemostasis").rarity_name(), "Rare",
		"hemostasis is a Rare card")


func test_platelet_plating_uses_existing_rule_keys() -> void:
	var def := _reg().get_def(&"platelet_plating")
	assert_not_null(def, "platelet_plating loads from data/upgrades")
	if def == null:
		return
	for key: String in ["shield_hits", "hitbox_mult", "speed_bonus"]:
		assert_true(RuleSet.DEFAULTS.has(key), "platelet_plating uses existing rule %s" % key)
		assert_true(def.effects.has(key), "platelet_plating declares rule %s" % key)
	for key in def.effects:
		assert_true(RuleSet.DEFAULTS.has(key), "platelet_plating uses existing rule %s" % key)


func test_hemostasis_uses_existing_rule_keys() -> void:
	var def := _reg().get_def(&"hemostasis")
	assert_not_null(def, "hemostasis loads from data/upgrades")
	if def == null:
		return
	for key: String in ["shield_hits", "shield_regen_time", "damage_mult"]:
		assert_true(RuleSet.DEFAULTS.has(key), "hemostasis uses existing rule %s" % key)
		assert_true(def.effects.has(key), "hemostasis declares rule %s" % key)
	for key in def.effects:
		assert_true(RuleSet.DEFAULTS.has(key), "hemostasis uses existing rule %s" % key)
