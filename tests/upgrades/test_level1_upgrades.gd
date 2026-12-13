extends GutTest
## UPG-L1: six data-only neon-synthwave cards built from existing rule keys.

const CARD_IDS := [&"neon_grid", &"chrome_pulse", &"laser_lattice", &"synth_overdrive",
	&"arcade_combo", &"capsule_magnet"]


func _reg() -> UpgradeRegistry:
	return UpgradeRegistry.load_dir()


func test_new_upgrade_ids_are_unique_and_loadable() -> void:
	var reg := _reg()
	var ids := {}
	var names := {}
	for id: StringName in CARD_IDS:
		assert_false(ids.has(id), "%s appears only once in the card list" % id)
		ids[id] = true
		var def := reg.get_def(id)
		assert_not_null(def, "%s loads from data/upgrades" % id)
		if def == null:
			continue
		assert_eq(def.id, id, "%s id matches its file" % id)
		assert_false(names.has(def.display_name), "%s has a unique display name" % def.display_name)
		names[def.display_name] = true


func test_new_upgrades_use_only_known_rule_keys() -> void:
	var reg := _reg()
	var expected := {
		&"neon_grid": ["cursor_wraps_back", "capsule_magnet"],
		&"chrome_pulse": ["fire_rate_mult", "chain_window"],
		&"laser_lattice": ["laser_width_mult", "shot_bounces"],
		&"synth_overdrive": ["fire_rate_mult", "spin_up_max"],
		&"arcade_combo": ["chain_window", "score_mult"],
		&"capsule_magnet": ["capsule_magnet", "capsule_drop_bonus"],
	}
	for id: StringName in CARD_IDS:
		var def := reg.get_def(id)
		assert_not_null(def, "%s loads from data/upgrades" % id)
		if def == null:
			continue
		assert_gt(def.effects.size(), 0, "%s bends at least one rule" % id)
		for key: String in expected[id]:
			assert_true(RuleSet.DEFAULTS.has(key), "%s uses existing rule %s" % [id, key])
			assert_true(def.effects.has(key), "%s declares rule %s" % [id, key])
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
		assert_gt(def.rarity_weight(), 0.0, "%s has a positive draft weight" % id)
