extends GutTest
## UPG-3: three trade-off rule-bender cards built from existing rule keys.

const CARD_IDS := [&"gamblers_bar", &"siege_mode", &"hot_wire"]


func _reg() -> UpgradeRegistry:
	return UpgradeRegistry.load_dir()


func test_new_cards_load_and_validate() -> void:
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
		for key in def.effects:
			assert_true(RuleSet.DEFAULTS.has(key), "%s uses existing rule %s" % [id, key])


func test_new_cards_compile_expected_rules() -> void:
	var reg := _reg()

	var gambler := RuleSet.from_upgrades([reg.get_def(&"gamblers_bar")])
	assert_eq(gambler.i("capsule_double_every"), 2)
	assert_eq(gambler.i("shield_hits"), 1)

	var siege := RuleSet.from_upgrades([reg.get_def(&"siege_mode")])
	assert_almost_eq(siege.f("fire_rate_mult"), 0.65, 0.0001)
	assert_almost_eq(siege.f("damage_mult"), 2.2, 0.0001)
	assert_almost_eq(siege.f("laser_width_mult"), 1.3, 0.0001)

	var hot := RuleSet.from_upgrades([reg.get_def(&"hot_wire")])
	assert_true(hot.b("cursor_keep"))
	assert_eq(hot.i("graze_cursor_every"), 8)
	assert_almost_eq(hot.f("hitbox_mult"), 1.15, 0.0001)


func test_new_cards_are_draftable() -> void:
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
