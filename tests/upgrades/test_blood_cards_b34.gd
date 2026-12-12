extends GutTest
## UPG-11: two data-only blood cards built from existing rule keys.

const CARD_IDS := [&"clotting_factor", &"adrenaline"]


func _reg() -> UpgradeRegistry:
	return UpgradeRegistry.load_dir()


func test_b34_cards_load_and_validate() -> void:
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
	assert_eq(_reg().get_def(&"clotting_factor").rarity_name(), "Uncommon",
		"clotting_factor is an Uncommon card")
	assert_eq(_reg().get_def(&"adrenaline").rarity_name(), "Rare",
		"adrenaline is a Rare card")


func test_clotting_factor_uses_existing_rule_keys() -> void:
	var def := _reg().get_def(&"clotting_factor")
	assert_not_null(def, "clotting_factor loads from data/upgrades")
	if def == null:
		return
	for key: String in ["shield_hits", "speed_bonus"]:
		assert_true(RuleSet.DEFAULTS.has(key), "clotting_factor uses existing rule %s" % key)
		assert_true(def.effects.has(key), "clotting_factor declares rule %s" % key)
	for key in def.effects:
		assert_true(RuleSet.DEFAULTS.has(key), "clotting_factor uses existing rule %s" % key)


func test_adrenaline_uses_existing_rule_keys() -> void:
	var def := _reg().get_def(&"adrenaline")
	assert_not_null(def, "adrenaline loads from data/upgrades")
	if def == null:
		return
	for key: String in ["damage_mult", "fire_rate_mult", "hitbox_mult"]:
		assert_true(RuleSet.DEFAULTS.has(key), "adrenaline uses existing rule %s" % key)
		assert_true(def.effects.has(key), "adrenaline declares rule %s" % key)
	for key in def.effects:
		assert_true(RuleSet.DEFAULTS.has(key), "adrenaline uses existing rule %s" % key)
