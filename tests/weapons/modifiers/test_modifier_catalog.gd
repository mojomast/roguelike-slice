extends GutTest
## EVO-MOD-1: Program B modifier family catalog, compatibility and legacy layer mapping.

const EXPECTED_FAMILIES: Array[StringName] = [
	&"delivery", &"movement", &"element", &"trigger", &"transformation",
]

const EXPECTED_MODIFIERS: Dictionary = {
	&"delivery": [&"burst", &"continuous", &"delayed", &"orbiting", &"deployable", &"returning", &"echoed"],
	&"movement": [&"corkscrew", &"seeking", &"wave", &"curved", &"boomerang", &"teleporting", &"gravity_affected"],
	&"element": [&"plasma", &"electrical", &"cryogenic", &"thermal", &"biological", &"void", &"temporal"],
	&"trigger": [&"on_hit", &"on_destruction", &"on_graze", &"on_perfect_reflection", &"on_charge_threshold", &"on_weapon_swap", &"on_shield_break", &"on_combo_milestone"],
	&"transformation": [&"beam_to_pulses", &"projectiles_to_orbiters", &"explosions_to_fields", &"reflect_to_charge", &"excess_to_delayed", &"movement_to_energy"],
}

const EXPECTED_LIMITS: Dictionary = {
	&"delivery": 1,
	&"movement": 1,
	&"element": 2,
	&"trigger": 2,
	&"transformation": 1,
}


func _incompatible(entry: Dictionary) -> Array[StringName]:
	var out: Array[StringName] = []
	var raw: Variant = entry.get("incompatible_with", [])
	if typeof(raw) == TYPE_ARRAY:
		for item: Variant in raw:
			out.append(StringName(String(item)))
	return out


func test_every_family_lists_its_modifiers_with_audio_and_visual_keys() -> void:
	var catalog := ModifierCatalog.load_dir()
	var errors := catalog.validation_errors()
	assert_eq(errors.size(), 0, "\n".join(errors))
	assert_eq(catalog.ids().size(), EXPECTED_FAMILIES.size(), "all five families load")
	for family_id in EXPECTED_FAMILIES:
		var def := catalog.family(family_id)
		assert_not_null(def, "%s family loads" % family_id)
		if def == null:
			continue
		assert_gt(def.effective_slot_limit(), 0, "%s has a positive slot limit" % family_id)
		assert_eq(def.slot_limit, int(EXPECTED_LIMITS[family_id]),
			"%s slot limit matches the program" % family_id)
		var expected_ids: Array = EXPECTED_MODIFIERS[family_id]
		assert_eq(def.modifiers.size(), expected_ids.size(),
			"%s lists every program modifier" % family_id)
		for raw_id: Variant in expected_ids:
			var id := StringName(String(raw_id))
			var entry := def.modifier(id)
			assert_false(entry.is_empty(), "%s/%s exists" % [family_id, id])
			if entry.is_empty():
				continue
			assert_eq(catalog.family_of(id), family_id, "family_of(%s) is %s" % [id, family_id])
			for key in ["id", "display_name", "summary", "audio_accent", "visual_key",
					"incompatible_with", "conflict_reason"]:
				assert_true(entry.has(key), "%s/%s has %s" % [family_id, id, key])
			for text_key in ["display_name", "summary", "audio_accent", "visual_key"]:
				var text := String(entry.get(text_key, "")).strip_edges()
				assert_ne(text, "", "%s/%s has a non-empty %s" % [family_id, id, text_key])
			assert_ne(String(entry.get("audio_accent", "")), "",
				"%s/%s names an audio accent" % [family_id, id])
			assert_ne(String(entry.get("visual_key", "")), "",
				"%s/%s names a visual key" % [family_id, id])


func test_compatibility_rules_are_symmetric_and_explain_conflicts() -> void:
	var catalog := ModifierCatalog.load_dir()
	var errors := catalog.validation_errors()
	assert_eq(errors.size(), 0, "\n".join(errors))
	var conflict_pairs := 0
	for id in catalog.modifier_ids():
		var entry := catalog.modifier(id)
		var conflicts := _incompatible(entry)
		for other in conflicts:
			conflict_pairs += 1
			assert_ne(other, id, "%s is not incompatible with itself" % id)
			var other_entry := catalog.modifier(other)
			assert_false(other_entry.is_empty(), "%s names a known conflict %s" % [id, other])
			if other_entry.is_empty():
				continue
			assert_true(_incompatible(other_entry).has(id),
				"incompatibility %s <-> %s is symmetric" % [id, other])
			var reason := String(entry.get("conflict_reason", "")).strip_edges()
			assert_ne(reason, "", "%s explains its conflict with %s" % [id, other])
			var forward := catalog.can_add([other], id)
			assert_false(bool(forward.get("ok", true)),
				"%s cannot be added alongside %s" % [id, other])
			var forward_reason := String(forward.get("reason", "")).strip_edges()
			assert_ne(forward_reason, "", "refusal for %s + %s is player-readable" % [id, other])
			assert_true(forward_reason.contains(String(entry.get("display_name", ""))),
				"refusal names %s" % entry.get("display_name", id))
			assert_true(forward_reason.contains(String(other_entry.get("display_name", ""))),
				"refusal names %s" % other_entry.get("display_name", other))
			assert_true(forward_reason.contains(reason),
				"refusal carries the conflict reason for %s + %s" % [id, other])
			var reverse := catalog.can_add([id], other)
			assert_false(bool(reverse.get("ok", true)),
				"reverse order also refuses %s + %s" % [id, other])
			assert_ne(String(reverse.get("reason", "")).strip_edges(), "",
				"reverse refusal is player-readable")
	assert_gt(conflict_pairs, 0, "the catalog declares at least one conflict")
	var library := ArchetypeLibrary.load_dir()
	var solar := library.get_def(&"solar_lance")
	assert_not_null(solar)
	assert_true(catalog.compatible_with_archetype(solar, &"plasma"),
		"Solar Lance accepts an element modifier")
	assert_false(catalog.compatible_with_archetype(solar, &"burst"),
		"Solar Lance rejects a delivery modifier outside its compatible families")
	var mirror := library.get_def(&"mirror_engine")
	assert_not_null(mirror)
	assert_true(catalog.compatible_with_archetype(mirror, &"burst"),
		"Mirror Engine accepts delivery")
	assert_false(catalog.compatible_with_archetype(mirror, &"plasma"),
		"Mirror Engine does not list element as compatible")
	assert_false(catalog.compatible_with_archetype(solar, &"not_a_modifier"),
		"unknown modifiers never fit an archetype")
	assert_false(catalog.compatible_with_archetype(null, &"plasma"),
		"a null archetype is never compatible")


func test_family_slot_limits_are_enforced() -> void:
	var catalog := ModifierCatalog.load_dir()
	var ok := catalog.can_add([], &"burst")
	assert_true(bool(ok.get("ok", false)), "an empty slot accepts a delivery modifier")
	assert_eq(String(ok.get("reason", "")), "", "a successful add has no refusal reason")

	var delivery_full := catalog.can_add([&"burst"], &"orbiting")
	assert_false(bool(delivery_full.get("ok", true)),
		"delivery takes only one modifier")
	var delivery_reason := String(delivery_full.get("reason", ""))
	assert_true(delivery_reason.contains("1/1"), "delivery refusal explains the slot count")
	assert_true(delivery_reason.contains("Orbiting"), "delivery refusal names the new modifier")

	var movement_full := catalog.can_add([&"corkscrew"], &"seeking")
	assert_false(bool(movement_full.get("ok", true)), "movement takes only one modifier")

	var element_one := catalog.can_add([&"plasma"], &"electrical")
	assert_true(bool(element_one.get("ok", false)), "element accepts a second modifier")
	var element_full := catalog.can_add([&"plasma", &"electrical"], &"biological")
	assert_false(bool(element_full.get("ok", true)), "element stops at two modifiers")
	assert_true(String(element_full.get("reason", "")).contains("2/2"),
		"element refusal explains the slot count")

	var trigger_one := catalog.can_add([&"on_hit"], &"on_graze")
	assert_true(bool(trigger_one.get("ok", false)), "trigger accepts a second modifier")
	var trigger_full := catalog.can_add([&"on_hit", &"on_graze"], &"on_destruction")
	assert_false(bool(trigger_full.get("ok", true)), "trigger stops at two modifiers")

	var transform_full := catalog.can_add([&"beam_to_pulses"], &"explosions_to_fields")
	assert_false(bool(transform_full.get("ok", true)), "transformation takes only one modifier")

	var duplicate := catalog.can_add([&"burst"], &"burst")
	assert_false(bool(duplicate.get("ok", true)), "a duplicate still consumes its slot")

	var unknown := catalog.can_add([], &"not_a_modifier")
	assert_false(bool(unknown.get("ok", true)), "unknown modifiers are refused")
	assert_ne(String(unknown.get("reason", "")).strip_edges(), "",
		"unknown modifier refusal is player-readable")

	var conflict := catalog.can_add([&"cryogenic"], &"thermal")
	assert_false(bool(conflict.get("ok", true)), "incompatibilities are refused before slots fill")
	var conflict_reason := String(conflict.get("reason", ""))
	assert_true(conflict_reason.contains("Cryogenic") and conflict_reason.contains("Thermal"),
		"conflict refusal names both modifiers")


func test_existing_weave_layers_map_onto_families() -> void:
	var catalog := ModifierCatalog.load_dir()
	var ids: Array = LayerLibrary.layer_ids()
	assert_gt(ids.size(), 0, "the weave library has layers to map")
	for raw_id: Variant in ids:
		var layer_id := StringName(String(raw_id))
		var family_id := catalog.map_layer(layer_id)
		assert_true(ArchetypeDef.FAMILIES.has(family_id),
			"existing layer %s maps onto a known family, got %s" % [layer_id, family_id])
	var expected: Dictionary = {
		&"beam": &"delivery",
		&"burst": &"delivery",
		&"orbit": &"delivery",
		&"mine": &"delivery",
		&"boomerang": &"movement",
		&"helix": &"movement",
		&"wave": &"movement",
		&"homing": &"movement",
		&"phase": &"movement",
		&"burn": &"element",
		&"shock": &"element",
		&"void": &"element",
		&"explode": &"trigger",
		&"lightning": &"trigger",
		&"spawn": &"trigger",
	}
	for layer_id: Variant in expected.keys():
		assert_eq(catalog.map_layer(layer_id), expected[layer_id],
			"legacy layer %s maps to %s" % [layer_id, expected[layer_id]])
	for mod_raw: Variant in LayerLibrary.mods():
		var mod := mod_raw as LayerModDef
		if mod == null:
			continue
		assert_true(ArchetypeDef.FAMILIES.has(catalog.map_layer(mod.id)),
			"layer mod %s maps onto a family through its grants" % mod.id)
	assert_eq(catalog.map_layer(&"not_a_layer"), &"",
		"unknown layer ids map to no family")
