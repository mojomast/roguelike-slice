extends GutTest
## UPG-8: three data-only rule-bender cards built from existing rule keys.

const CARD_IDS := [&"heavy_rounds", &"thrill_seeker", &"combo_keeper"]


func _reg() -> UpgradeRegistry:
	return UpgradeRegistry.load_dir()


func test_b23_cards_load_and_validate() -> void:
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


func test_b23_cards_use_known_rule_keys() -> void:
	var reg := _reg()
	var expected := {
		&"heavy_rounds": ["damage_mult", "fire_rate_mult"],
		&"thrill_seeker": ["rank_rate", "score_mult"],
		&"combo_keeper": ["chain_window"],
	}
	for id: StringName in CARD_IDS:
		var def := reg.get_def(id)
		assert_not_null(def, "%s loads from data/upgrades" % id)
		if def == null:
			continue
		var keys: Array = expected[id]
		for key: String in keys:
			assert_true(RuleSet.DEFAULTS.has(key), "%s uses existing rule %s" % [id, key])
			assert_true(def.effects.has(key), "%s declares rule %s" % [id, key])
		for key in def.effects:
			assert_true(RuleSet.DEFAULTS.has(key), "%s uses existing rule %s" % [id, key])


func test_b23_cards_are_draftable() -> void:
	var reg := _reg()
	var seen := {}
	for seed: int in 1500:
		for def in reg.roll_offer(SeededRng.new(seed), [], 3):
			seen[def.id] = true
	for id: StringName in CARD_IDS:
		assert_true(seen.has(id), "%s appears in draft offers" % id)
