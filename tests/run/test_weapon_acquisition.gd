extends GutTest
## WI-ACQUIRE contract: whole executable WeaponDef catalog, sorted stable
## categories, seeded private opening/recurring offers, equipped/banished/
## unknown handling, and previews with no caller RNG/run mutation.

var _catalog: WeaponOfferCatalog


func before_all() -> void:
	_catalog = WeaponOfferCatalog.load_live()


func test_every_shipped_weapon_def_is_catalogued_once_in_the_right_category() -> void:
	assert_not_null(_catalog)
	if _catalog == null:
		return
	var expected := {}
	for raw_id: Variant in WeaponLibrary.ids():
		expected[String(raw_id)] = true
	assert_eq(_catalog.size(), expected.size(), "every live WeaponDef has one catalog entry")
	var entries := _catalog.entries()
	assert_eq(entries.size(), _catalog.size())
	var seen := {}
	var previous := ""
	for entry: WeaponOfferCatalog.Entry in entries:
		assert_not_null(entry)
		if entry == null:
			continue
		var weapon := WeaponLibrary.get_weapon(entry.weapon_id)
		assert_not_null(weapon, "%s has a live WeaponDef" % entry.weapon_id)
		if weapon == null:
			continue
		var key := String(entry.weapon_id)
		assert_false(seen.has(key), "duplicate catalog entry %s" % key)
		seen[key] = true
		assert_true(key > previous, "catalog stays sorted by id (%s after %s)" % [key, previous])
		previous = key
		assert_eq(entry.display_name, weapon.display_name)
		assert_false(entry.role.is_empty(), "%s names a role" % key)
		assert_false(entry.description.is_empty(), "%s describes the gun" % key)
		assert_true(entry.equip_text_for_slot(0).contains("slot A"))
		assert_true(entry.equip_text_for_slot(1).contains("slot B"))
		assert_true(entry.equip_text_for_slot(0).contains("no card or purchase"))
		if weapon.kind == WeaponDef.Kind.MISSILE:
			assert_true(entry.is_secondary(), "%s missile kind is secondary" % key)
		assert_eq(entry.is_primary(), entry.category == WeaponOfferCatalog.CATEGORY_PRIMARY)
		assert_eq(entry.is_secondary(), entry.category == WeaponOfferCatalog.CATEGORY_SECONDARY)
	assert_eq(seen.size(), expected.size())
	for id: StringName in [&"shot", &"double", &"laser", &"arc", &"rail", &"split_beam", &"wave"]:
		var entry := _catalog.get_entry(id)
		assert_not_null(entry, "%s is catalogued" % id)
		if entry != null:
			assert_true(entry.is_primary(), "%s is a primary" % id)
	for id: StringName in [&"missile", &"missile_photon", &"missile_spread", &"missile_two_way",
			&"clot_bomb", &"mine_layer"]:
		var entry := _catalog.get_entry(id)
		assert_not_null(entry, "%s is catalogued" % id)
		if entry != null:
			assert_true(entry.is_secondary(), "%s is a secondary" % id)
	var mine_layer := _catalog.get_entry(&"mine_layer")
	assert_not_null(mine_layer)
	if mine_layer != null:
		assert_eq(mine_layer.kind, WeaponDef.Kind.PROJECTILE, "mine_layer fires projectiles but owns the missile slot")
	assert_eq(_catalog.primary_entries().size() + _catalog.secondary_entries().size(), _catalog.size())
	assert_eq(_catalog.by_category(WeaponOfferCatalog.CATEGORY_PRIMARY).size(),
		_catalog.primary_entries().size())
	assert_eq(_catalog.by_category(WeaponOfferCatalog.CATEGORY_SECONDARY).size(),
		_catalog.secondary_entries().size())
	assert_null(_catalog.get_entry(&"not_a_weapon"))
	assert_false(_catalog.has(&"not_a_weapon"))
	assert_null(_catalog.get_entry(&"arc_coil"), "upgrade cards are not catalogued as acquired guns")
	for pending_id: StringName in [&"thunder_cathedral", &"blood_bloom", &"orbital_foundry",
			&"phase_guillotine", &"singularity_driver", &"storm_harvester",
			&"prismatic_choir", &"void_anchors"]:
		assert_null(_catalog.get_entry(pending_id), "queued archetype %s is not selectable" % pending_id)


func test_catalog_records_existing_cards_and_covers_guns_with_no_card() -> void:
	var entry_arc := _catalog.get_entry(&"arc")
	assert_not_null(entry_arc)
	if entry_arc != null:
		assert_eq(entry_arc.source_card_id, &"arc_coil")
		assert_eq(entry_arc.source_rule, "double_weapon")
	for id: StringName in [&"shot", &"double", &"laser", &"missile", &"missile_photon",
			&"missile_spread", &"missile_two_way"]:
		var entry := _catalog.get_entry(id)
		assert_not_null(entry, "%s has no existing card but is still catalogued" % id)
		if entry != null:
			assert_eq(entry.source_card_id, &"", "%s is a direct acquisition" % id)
	var registry := UpgradeRegistry.load_dir()
	for card: UpgradeDef in registry.all():
		for rule: String in WeaponOfferCatalog.WEAPON_RULES:
			if not card.effects.has(rule):
				continue
			var weapon_id := StringName(String(card.effects[rule]))
			var entry := _catalog.get_entry(weapon_id)
			assert_not_null(entry, "%s card maps live weapon %s" % [card.id, weapon_id])
			if entry != null:
				assert_ne(entry.source_card_id, &"", "%s records an existing card mapping" % weapon_id)


func test_opening_offer_is_three_unique_reproducible_primary_choices() -> void:
	var first := WeaponAcquisition.opening_offer(_catalog, 1234)
	var second := WeaponAcquisition.opening_offer(_catalog, 1234)
	assert_eq(first.size(), 3, "fresh opening has three choices")
	assert_eq(_entry_ids(first), _entry_ids(second), "same seed reproduces the opening offer")
	var unique := {}
	for entry: WeaponOfferCatalog.Entry in first:
		assert_not_null(entry)
		if entry == null:
			continue
		assert_true(entry.is_primary(), "opening offers primary guns")
		assert_ne(entry.weapon_id, WeaponOfferCatalog.DEFAULT_PRIMARY_ID,
			"standard shot is the explicit keep action, not a shuffled opening card")
		unique[entry.weapon_id] = true
	assert_eq(unique.size(), 3, "opening choices are distinct")


func test_fixed_small_seed_batch_sees_more_than_double_and_laser() -> void:
	var seen := {}
	var non_stock := {}
	var offer_shapes := {}
	for seed in 12:
		var offer := WeaponAcquisition.opening_offer(_catalog, seed)
		assert_eq(offer.size(), 3, "seed %d still has three choices" % seed)
		for entry: WeaponOfferCatalog.Entry in offer:
			seen[entry.weapon_id] = true
			if entry.weapon_id != &"shot" and entry.weapon_id != &"double" \
					and entry.weapon_id != &"laser":
				non_stock[entry.weapon_id] = true
		offer_shapes[str(_entry_ids(offer))] = true
	assert_gt(seen.size(), 8, "12 seeds show a broad identity spread, saw %d" % seen.size())
	assert_gt(non_stock.size(), 5, "12 seeds see more than the stock trio, saw %d" % non_stock.size())
	assert_gt(offer_shapes.size(), 4, "opening choices rotate across seeds")


func test_recurring_offer_rotates_primary_and_secondary_and_is_deterministic() -> void:
	var categories := {}
	var seen := {}
	for seed in 8:
		for sector in range(1, RunState.TOTAL_SECTORS):
			var first := WeaponAcquisition.recurring_offer(_catalog, seed, sector, {"slot": 0})
			var second := WeaponAcquisition.recurring_offer(_catalog, seed, sector, {"slot": 0})
			assert_not_null(first, "seed %d sector %d has an eligible acquisition" % [seed, sector])
			if first == null:
				continue
			assert_not_null(second)
			if second != null:
				assert_eq(first.weapon_id, second.weapon_id, "recurring preview is deterministic")
			categories[first.category] = true
			seen[first.weapon_id] = true
	assert_true(categories.has(WeaponOfferCatalog.CATEGORY_PRIMARY), "recurring offers include primaries")
	assert_true(categories.has(WeaponOfferCatalog.CATEGORY_SECONDARY), "recurring offers include secondaries")
	assert_gt(seen.size(), 5, "recurring offers rotate across seeds and sectors, saw %d" % seen.size())


func test_explicit_primary_and_secondary_handling_are_distinct() -> void:
	for seed in 6:
		var primary := WeaponAcquisition.recurring_offer(_catalog, seed, 2,
			{"slot": 0, "category": &"primary"})
		assert_not_null(primary, "primary offer exists for seed %d" % seed)
		if primary != null:
			assert_true(primary.is_primary(), "explicit primary returns a primary")
		var secondary := WeaponAcquisition.recurring_offer(_catalog, seed, 2,
			{"slot": 1, "category": &"secondary"})
		assert_not_null(secondary, "secondary offer exists for seed %d" % seed)
		if secondary != null:
			assert_true(secondary.is_secondary(), "explicit secondary returns a secondary")
	assert_true(WeaponAcquisition.is_eligible(_catalog, &"missile_photon", {"category": &"secondary"}))
	assert_false(WeaponAcquisition.is_eligible(_catalog, &"missile_photon", {"category": &"primary"}))
	assert_true(WeaponAcquisition.is_eligible(_catalog, &"arc", {"category": &"primary"}))
	assert_false(WeaponAcquisition.is_eligible(_catalog, &"arc", {"category": &"secondary"}))


func test_equipped_banished_and_unknown_choices_are_handled() -> void:
	assert_null(_catalog.get_entry(&"unknown_weapon"))
	assert_false(WeaponAcquisition.is_eligible(_catalog, &"unknown_weapon", {}))
	var noisy := {
		"slot": 99,
		"owned": [&"arc", &"not_real", 42],
		"other_owned": ["bad", null],
		"banished": [&"rail_driver", &"clot_bomb", "junk"],
		"exclude": [&"rail", 3.5],
		"category": &"primary",
	}
	for seed in 10:
		var found := WeaponAcquisition.recurring_offer(_catalog, seed, 1, noisy)
		assert_not_null(found)
		if found == null:
			continue
		assert_ne(found.weapon_id, &"arc", "owned id is excluded")
		assert_ne(found.weapon_id, &"rail", "banished card id excludes its mapped weapon")
		assert_ne(found.weapon_id, &"not_real")
		assert_true(found.is_primary())
	for seed in 10:
		var found_secondary := WeaponAcquisition.recurring_offer(_catalog, seed, 2, {
			"slot": 0,
			"category": &"secondary",
			"owned": [&"missile_photon"],
			"banished": [&"missile"],
			"exclude": [&"clot_bomb", "unknown"],
		})
		assert_not_null(found_secondary, "a secondary remains eligible")
		if found_secondary == null:
			continue
		assert_ne(found_secondary.weapon_id, &"missile_photon")
		assert_ne(found_secondary.weapon_id, &"missile")
		assert_ne(found_secondary.weapon_id, &"clot_bomb")
		assert_true(found_secondary.is_secondary())
	var all_ids := _catalog.ids()
	assert_null(WeaponAcquisition.recurring_offer(_catalog, 4, 1, {"banished": all_ids}),
		"all banished leaves no acquisition")
	var owned_card := WeaponAcquisition.recurring_offer(_catalog, 19, 3, {
		"slot": 0,
		"category": &"primary",
		"owned": [&"rail_driver"],
	})
	assert_not_null(owned_card)
	if owned_card != null:
		assert_ne(owned_card.weapon_id, &"rail", "an equipped card id excludes the same weapon identity")


func test_opening_offer_respects_banished_owned_and_exclude_context() -> void:
	for seed in 6:
		var offer := WeaponAcquisition.opening_offer(_catalog, seed, {
			"slot": 1,
			"owned": [&"rail"],
			"other_owned": [&"wave"],
			"banished": [&"arc_coil"],
			"exclude": [&"helix"],
		})
		assert_eq(offer.size(), 3)
		for entry: WeaponOfferCatalog.Entry in offer:
			assert_ne(entry.weapon_id, &"arc", "banished card id excludes Arc")
			assert_ne(entry.weapon_id, &"rail", "owned primary is excluded")
			assert_ne(entry.weapon_id, &"wave", "excluded id is skipped")
			assert_ne(entry.weapon_id, &"helix", "excluded id is skipped")
			assert_ne(entry.weapon_id, &"shot", "standard gun stays explicit keep")


func test_repeated_offers_avoid_identities_held_by_the_chosen_slot() -> void:
	var owned: Array[StringName] = []
	var chosen: Array[StringName] = []
	for _i in 5:
		var offer := WeaponAcquisition.recurring_offer(_catalog, 21, 2, {
			"slot": 0,
			"category": &"primary",
			"owned": owned,
		})
		assert_not_null(offer)
		if offer == null:
			return
		assert_false(chosen.has(offer.weapon_id), "chosen slot never gets the same identity twice")
		chosen.append(offer.weapon_id)
		owned.append(offer.weapon_id)
	assert_eq(chosen.size(), 5)


func test_parked_slot_identities_are_deprioritized_until_fresh_ones_run_out() -> void:
	var all_primary := _catalog.primary_entries()
	var fresh_id := &"split_beam"
	var other_owned: Array[StringName] = []
	for entry: WeaponOfferCatalog.Entry in all_primary:
		if entry.weapon_id != fresh_id:
			other_owned.append(entry.weapon_id)
	var offer := WeaponAcquisition.recurring_offer(_catalog, 5, 3, {
		"slot": 0,
		"category": &"primary",
		"other_owned": other_owned,
	})
	assert_not_null(offer)
	if offer != null:
		assert_eq(offer.weapon_id, fresh_id, "fresh identity beats identities held only by the parked slot")
	var target_owned: Array[StringName] = []
	for entry: WeaponOfferCatalog.Entry in all_primary:
		if entry.weapon_id != fresh_id:
			target_owned.append(entry.weapon_id)
	var only_target_left := WeaponAcquisition.recurring_offer(_catalog, 5, 3, {
		"slot": 0,
		"category": &"primary",
		"owned": target_owned,
	})
	assert_not_null(only_target_left)
	if only_target_left != null:
		assert_eq(only_target_left.weapon_id, fresh_id)
	target_owned.append(fresh_id)
	assert_null(WeaponAcquisition.recurring_offer(_catalog, 5, 3, {
		"slot": 0,
		"category": &"primary",
		"owned": target_owned,
	}), "no acquisition remains once the chosen slot owns every primary")


func test_offer_preview_does_not_consume_caller_rng_or_mutate_run() -> void:
	var registry := UpgradeRegistry.load_dir()
	var control := RunState.new(777)
	control.variety_seed = 777
	var previewed := RunState.new(777)
	previewed.variety_seed = 777
	var before := RunSnapshot.capture(previewed)
	var owned: Array[StringName] = [&"arc"]
	var banished: Array[StringName] = [&"rail_driver"]
	var context := {
		"slot": previewed.rack.active,
		"owned": owned,
		"banished": banished,
		"exclude": [&"wave"],
	}
	var opening := WeaponAcquisition.opening_offer(_catalog, previewed.run_seed, context)
	var recurring := WeaponAcquisition.recurring_offer(_catalog, previewed.run_seed, 1, context)
	assert_eq(opening.size(), 3)
	assert_not_null(recurring)
	var after := RunSnapshot.capture(previewed)
	assert_eq_deep(after, before)
	assert_eq(owned.size(), 1, "context arrays are copied, not mutated")
	assert_eq(banished.size(), 1)
	var draft_control := _card_ids(control.roll_draft(registry))
	var draft_previewed := _card_ids(previewed.roll_draft(registry))
	assert_eq(draft_control, draft_previewed,
		"preview does not consume the existing draft RNG; both runs roll the same cards")
	var run_draft_a := WeaponAcquisition.opening_offer(_catalog, 777)
	var run_draft_b := WeaponAcquisition.opening_offer(_catalog, 777)
	assert_eq(_entry_ids(run_draft_a), _entry_ids(run_draft_b),
		"private seed/salt previews are reproducible without global RNG")


func _entry_ids(entries: Array[WeaponOfferCatalog.Entry]) -> PackedStringArray:
	var out := PackedStringArray()
	for entry: WeaponOfferCatalog.Entry in entries:
		out.append(String(entry.weapon_id))
	return out


func _card_ids(cards: Array[UpgradeDef]) -> PackedStringArray:
	var out := PackedStringArray()
	for card: UpgradeDef in cards:
		out.append(String(card.id))
	return out
