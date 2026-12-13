extends GutTest
## LOADOUT-1 contract tests: named starting-loadout presets. The module is
## standalone, so every test hands it the known weapon/modifier ids directly.

const KNOWN_WEAPONS := [&"shot", &"laser", &"ripple"]
const KNOWN_MODIFIERS := [&"double_shot", &"shield", &"rapid_fire"]


func test_save_and_apply_preset() -> void:
	var presets := LoadoutPresets.new()
	presets.save_preset("Classic", {
		"ship": &"standard",
		"weapon": &"shot",
		"options": 2,
		"modifiers": [&"double_shot", &"shield"],
	})
	assert_eq(presets.presets(), ["Classic"], "saving names the preset once")

	var loadout := presets.apply("Classic", KNOWN_WEAPONS, KNOWN_MODIFIERS)
	assert_true(bool(loadout["found"]), "the saved preset is found")
	assert_eq(loadout["ship"], &"standard", "the ship id is carried through")
	assert_eq(loadout["weapon"], &"shot", "the primary weapon is applied")
	assert_eq(int(loadout["options"]), 2, "the option count is applied")
	assert_eq(_signature(loadout["modifiers"]), "double_shot|shield",
		"known modifiers are applied in saved order")

	var dropped: Dictionary = loadout["dropped"]
	assert_eq(String(dropped["weapon"]), "", "no weapon is dropped")
	assert_true((dropped["modifiers"] as Array).is_empty(), "no modifier is dropped")

	presets.save_preset("Classic", {
		"ship": &"standard",
		"weapon": &"laser",
		"options": 1,
		"modifiers": [],
	})
	assert_eq(presets.presets(), ["Classic"], "replacing a preset keeps its slot")
	var replaced := presets.apply("Classic", KNOWN_WEAPONS, KNOWN_MODIFIERS)
	assert_eq(replaced["weapon"], &"laser", "the replacement loadout wins")
	assert_eq(int(replaced["options"]), 1, "the replacement option count wins")


func test_invalid_ids_are_dropped() -> void:
	var presets := LoadoutPresets.new()
	presets.save_preset("Mixed", {
		"ship": &"standard",
		"weapon": &"ghost_cannon",
		"options": 3,
		"modifiers": [&"shield", &"ghost_mod", &"ghost_cannon"],
	})

	var loadout := presets.apply("Mixed", KNOWN_WEAPONS, KNOWN_MODIFIERS)
	assert_eq(loadout["weapon"], &"", "an unknown weapon id empties the slot")
	assert_eq(int(loadout["options"]), 3, "an invalid id does not disturb the options")
	assert_eq(_signature(loadout["modifiers"]), "shield",
		"only known modifiers survive")

	var dropped: Dictionary = loadout["dropped"]
	assert_eq(String(dropped["weapon"]), "ghost_cannon",
		"the dropped weapon is reported")
	assert_eq(_signature(dropped["modifiers"]), "ghost_mod|ghost_cannon",
		"every dropped modifier is reported in saved order")

	var missing := presets.apply("Never Saved", KNOWN_WEAPONS, KNOWN_MODIFIERS)
	assert_false(bool(missing["found"]), "an unknown preset is not found")
	assert_eq(missing["weapon"], &"", "an unknown preset has no weapon")
	assert_true((missing["modifiers"] as Array).is_empty(),
		"an unknown preset has no modifiers")


func test_presets_persist_round_trip() -> void:
	var original := LoadoutPresets.new()
	original.save_preset("Alpha", {
		"ship": &"standard",
		"weapon": &"shot",
		"options": 1,
		"modifiers": [&"double_shot"],
	})
	original.save_preset("Beta", {
		"ship": &"interceptor",
		"weapon": &"laser",
		"options": 4,
		"modifiers": [&"shield", &"rapid_fire"],
	})
	var data := original.to_dict()
	var parsed: Variant = JSON.parse_string(JSON.stringify(data))
	assert_not_null(parsed, "to_dict() survives JSON")

	var restored := LoadoutPresets.new()
	assert_true(restored.from_dict(parsed), "valid data is accepted")
	assert_eq(restored.presets(), original.presets(), "save order is preserved")
	assert_eq(restored.to_dict(), data, "the round trip is byte-for-byte stable")

	var loadout := restored.apply("Beta", KNOWN_WEAPONS, KNOWN_MODIFIERS)
	assert_eq(loadout["ship"], &"interceptor", "the ship survives the round trip")
	assert_eq(loadout["weapon"], &"laser", "the weapon survives the round trip")
	assert_eq(int(loadout["options"]), 4, "the options survive the round trip")
	assert_eq(_signature(loadout["modifiers"]), "shield|rapid_fire",
		"the modifiers survive the round trip")

	assert_false(restored.from_dict("not a dictionary"), "a non-dictionary is rejected")
	assert_false(restored.from_dict({"version": 999, "presets": []}),
		"an unknown version is rejected")
	assert_false(restored.from_dict({"version": LoadoutPresets.VERSION}),
		"missing presets are rejected")
	assert_false(restored.from_dict({
		"version": LoadoutPresets.VERSION,
		"presets": [{"name": 7}],
	}), "a non-string name is rejected")
	assert_false(restored.from_dict({
		"version": LoadoutPresets.VERSION,
		"presets": [{"name": "Bad", "modifiers": [1]}],
	}), "a non-id modifier is rejected")
	assert_eq(restored.presets(), original.presets(),
		"rejected data leaves the current presets untouched")


func test_cap_drops_oldest() -> void:
	var presets := LoadoutPresets.new()
	var extra := 3
	for i in LoadoutPresets.MAX_PRESETS + extra:
		presets.save_preset("Preset %d" % i, {"weapon": &"shot"})

	var names := presets.presets()
	assert_eq(names.size(), LoadoutPresets.MAX_PRESETS, "the list is capped")
	assert_eq(names[0], "Preset %d" % extra, "the oldest preset drops first")
	assert_eq(names[names.size() - 1], "Preset %d" % (LoadoutPresets.MAX_PRESETS + extra - 1),
		"the newest preset stays last")
	assert_false(bool(presets.apply("Preset 0", KNOWN_WEAPONS, KNOWN_MODIFIERS)["found"]),
		"a dropped preset can no longer be applied")
	assert_true(bool(presets.apply("Preset %d" % extra, KNOWN_WEAPONS, KNOWN_MODIFIERS)["found"]),
		"the oldest kept preset still applies")


func _signature(ids: Array) -> String:
	var out: Array[String] = []
	for id: Variant in ids:
		out.append(str(id))
	return "|".join(out)
