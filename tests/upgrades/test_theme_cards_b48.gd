extends GutTest
## UPG-14R: two data-only themed rule-bender cards built from existing rule keys.

const CARD_IDS := [&"ink_outline", &"piston_surge"]


func _reg() -> UpgradeRegistry:
	return UpgradeRegistry.load_dir()


func test_b48_cards_load_and_validate() -> void:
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


func test_ink_outline_uses_existing_rule_keys() -> void:
	var reg := _reg()
	var def := reg.get_def(&"ink_outline")
	assert_not_null(def, "ink_outline loads from data/upgrades")
	if def == null:
		return
	assert_eq(def.rarity, UpgradeDef.Rarity.UNCOMMON, "ink_outline is Uncommon")
	for key: String in ["shield_hits", "speed_bonus"]:
		assert_true(RuleSet.DEFAULTS.has(key), "ink_outline uses existing rule %s" % key)
		assert_true(def.effects.has(key), "ink_outline declares rule %s" % key)
	for key in def.effects:
		assert_true(RuleSet.DEFAULTS.has(key), "ink_outline uses existing rule %s" % key)


func test_piston_surge_uses_existing_rule_keys() -> void:
	var reg := _reg()
	var def := reg.get_def(&"piston_surge")
	assert_not_null(def, "piston_surge loads from data/upgrades")
	if def == null:
		return
	assert_eq(def.rarity, UpgradeDef.Rarity.RARE, "piston_surge is Rare")
	for key: String in ["fire_rate_mult", "shield_hits"]:
		assert_true(RuleSet.DEFAULTS.has(key), "piston_surge uses existing rule %s" % key)
		assert_true(def.effects.has(key), "piston_surge declares rule %s" % key)
	for key in def.effects:
		assert_true(RuleSet.DEFAULTS.has(key), "piston_surge uses existing rule %s" % key)
