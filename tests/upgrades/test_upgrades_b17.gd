extends GutTest
## UPG-7: three data-only rule-bender cards built from existing rule keys.

const CARD_IDS := [&"bullet_eater", &"steady_hands", &"hive_mind"]


func _reg() -> UpgradeRegistry:
	return UpgradeRegistry.load_dir()


func test_b17_cards_load_and_validate() -> void:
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


func test_b17_cards_use_known_rule_keys() -> void:
	var reg := _reg()
	var expected := {
		&"bullet_eater": ["cancel_on_kill_radius", "score_mult"],
		&"steady_hands": ["hitbox_mult", "fire_rate_mult"],
		&"hive_mind": ["max_options", "options_block"],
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


func test_b17_cards_are_draftable() -> void:
	var reg := _reg()
	for id: StringName in CARD_IDS:
		var def := reg.get_def(id)
		assert_not_null(def, "%s is registered" % id)
		if def == null:
			continue
		assert_true(reg.all().has(def), "%s is in the draft pool" % id)
		assert_gt(def.rarity_weight(), 0.0, "%s has a positive draft weight" % id)
		if def.rarity_weight() <= 0.0:
			continue
		var eligible: Array[StringName] = [id]
		for candidate: UpgradeDef in reg.all():
			if candidate.id != id and eligible.size() < 3:
				eligible.append(candidate.id)
		for candidate: UpgradeDef in reg.all():
			if not eligible.has(candidate.id):
				reg.banish(candidate.id)
		var offer := reg.roll_offer(SeededRng.new(0), [], 3)
		reg.clear_banished()
		assert_eq(offer.size(), 3, "%s has a forced three-card offer" % id)
		assert_true(offer.any(func(card: UpgradeDef) -> bool: return card.id == id),
			"%s appears in its forced draft offer" % id)
