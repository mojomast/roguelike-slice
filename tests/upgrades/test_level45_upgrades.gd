extends GutTest
## UPG-L45: six data-only themed cards, three for the toon level and three for
## the biomech level, built from existing rule keys.

const CARD_IDS := [&"ink_overdrive", &"cel_shaded_plating", &"pop_art_barrage",
	&"hive_resonance", &"forge_temper", &"steam_surge"]


func _reg() -> UpgradeRegistry:
	return UpgradeRegistry.load_dir()


func test_new_upgrade_ids_are_unique_and_loadable() -> void:
	var reg := _reg()
	var seen := {}
	for id: StringName in CARD_IDS:
		assert_false(seen.has(id), "%s appears only once" % id)
		seen[id] = true
		var def := reg.get_def(id)
		assert_not_null(def, "%s loads from data/upgrades" % id)
		if def == null:
			continue
		assert_eq(def.id, id, "%s id matches its file" % id)
		var matches := reg.all().filter(func(card: UpgradeDef) -> bool: return card.id == id)
		assert_eq(matches.size(), 1, "%s is registered exactly once" % id)


func test_new_upgrades_use_only_known_rule_keys() -> void:
	var reg := _reg()
	for id: StringName in CARD_IDS:
		var def := reg.get_def(id)
		assert_not_null(def, "%s loads from data/upgrades" % id)
		if def == null:
			continue
		assert_gt(def.effects.size(), 0, "%s bends at least one rule" % id)
		for key in def.effects:
			assert_true(RuleSet.DEFAULTS.has(key), "%s uses existing rule %s" % [id, key])


func test_new_upgrades_have_names_and_descriptions() -> void:
	var reg := _reg()
	for id: StringName in CARD_IDS:
		var def := reg.get_def(id)
		assert_not_null(def, "%s loads from data/upgrades" % id)
		if def == null:
			continue
		assert_ne(def.display_name, "", "%s has a display name" % id)
		assert_ne(def.description, "", "%s has a description" % id)
		assert_ne(def.glyph, "", "%s has a glyph" % id)
		assert_true(def.rarity_name() in ["Common", "Uncommon", "Rare"],
			"%s uses a valid rarity" % id)
		assert_true("power" in def.tags, "%s is tagged as a power card" % id)
