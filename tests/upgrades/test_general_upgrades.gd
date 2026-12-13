extends GutTest
## UPG-X1: six generic build-defining cards built from existing rule keys.

const CARD_IDS: Array[StringName] = [
	&"overclocked_nerves", &"ghost_frame", &"bounty_scanner",
	&"slow_burn", &"boss_breaker", &"afterimage",
]


func _reg() -> UpgradeRegistry:
	return UpgradeRegistry.load_dir()


func test_new_upgrade_ids_are_unique_and_loadable() -> void:
	var reg := _reg()
	var resources := ResourceDirectory.load_all(UpgradeRegistry.DEFAULT_DIR)
	assert_eq(reg.size(), resources.size(), "every upgrade id is unique in the pool")
	for id: StringName in CARD_IDS:
		var def := reg.get_def(id)
		assert_not_null(def, "%s loads from data/upgrades" % id)
		if def == null:
			continue
		assert_eq(def.id, id, "%s id matches its file" % id)
		assert_true(reg.all().has(def), "%s is in the draft pool" % id)


func test_new_upgrades_use_only_known_rule_keys() -> void:
	for id: StringName in CARD_IDS:
		var def := _reg().get_def(id)
		assert_not_null(def, "%s loads from data/upgrades" % id)
		if def == null:
			continue
		assert_gt(def.effects.size(), 0, "%s bends at least one rule" % id)
		for key in def.effects:
			assert_true(RuleSet.DEFAULTS.has(key), "%s uses existing rule %s" % [id, key])


func test_new_upgrades_have_names_and_descriptions() -> void:
	for id: StringName in CARD_IDS:
		var def := _reg().get_def(id)
		assert_not_null(def, "%s loads from data/upgrades" % id)
		if def == null:
			continue
		assert_ne(def.display_name, "", "%s has a display name" % id)
		assert_ne(def.description, "", "%s has a description" % id)
		assert_ne(def.glyph, "", "%s has a glyph" % id)
		assert_true(def.rarity_name() in ["Common", "Uncommon", "Rare"],
			"%s uses a valid rarity" % id)
