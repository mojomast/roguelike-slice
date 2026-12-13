extends GutTest
## UPG-L23: six data-only themed cards built from existing rule keys.
## Three dress level 2's hard-surface pixel stage, three dress level 3's blood stage.

const CARD_IDS := [&"riveted_plating", &"bulkhead_brace", &"hazard_stripe",
	&"platelet_wall", &"plasma_surge", &"marrow_boost"]


func _reg() -> UpgradeRegistry:
	return UpgradeRegistry.load_dir()


func test_new_upgrade_ids_are_unique_and_loadable() -> void:
	var reg := _reg()
	var seen := {}
	for id: StringName in CARD_IDS:
		var def := reg.get_def(id)
		assert_not_null(def, "%s loads from data/upgrades" % id)
		if def == null:
			continue
		assert_eq(def.id, id, "%s id matches its file" % id)
		assert_false(seen.has(id), "%s id is unique" % id)
		seen[id] = true
	var resources := ResourceDirectory.load_all("res://data/upgrades")
	var defs := 0
	var all_ids := {}
	for res in resources:
		if res is UpgradeDef:
			defs += 1
			var raw_id: StringName = (res as UpgradeDef).id
			assert_false(all_ids.has(raw_id), "data/upgrades has no duplicate id %s" % raw_id)
			all_ids[raw_id] = true
	assert_gt(defs, 0, "data/upgrades contains UpgradeDef resources")
	assert_eq(reg.size(), defs, "every upgrade def is registered under a unique id")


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
		assert_between(def.glyph.length(), 1, 3, "%s has a short glyph" % id)
		assert_true(def.rarity_name() in ["Common", "Uncommon", "Rare"],
			"%s uses a valid rarity" % id)
		assert_false("weapon" in def.tags, "%s is not weapon-tagged" % id)
