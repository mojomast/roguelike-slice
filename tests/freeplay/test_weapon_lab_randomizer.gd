extends GutTest

const ROWS := {
	&"primary": "primary", &"missile": "missile", &"absorbed": "absorbed",
	&"infused": "infused", &"weave": "weave_layers", &"upgrades": "upgrade_ids",
	&"archetype": "archetype_id", &"evolution": "evolution_ids",
}


func before_each() -> void:
	WeaponLabConfig.set_archetype_provider(WeaponSystem.supported_archetypes)


func after_each() -> void:
	WeaponLabConfig.clear_archetype_provider()


func _locked_except(field: StringName = &"") -> Dictionary:
	var locks := {}
	for key: StringName in ROWS:
		locks[key] = key != field
	return locks


func _evolved() -> WeaponLabConfig.BuildConfig:
	var source := WeaponLabConfig.default_build(0)
	source.missile = &"missile"
	source.absorbed.assign([&"arc", &"shot"])
	source.infused.assign([&"blast", &"arc"])
	source.weave_layers.assign([&"shock", &"explode"])
	source.upgrade_ids.assign([&"family_beam_to_pulses", &"fusion_reactor", &"fusion_reactor"])
	source.archetype_id = &"chrono_fracture"
	source.evolution_ids.assign([&"last_tuesday_paradox", &"palimpsest_protocol"])
	assert_eq(source.validate(), [])
	return source


func test_same_seed_replays_a_varied_sequence_of_installable_builds() -> void:
	var rng := SeededRng.new(471)
	var replay := SeededRng.new(471)
	var source := WeaponLabConfig.default_build(1)
	var identities := {}
	var evolutions := {}
	var modifiers := {}
	var primaries := {}
	for i in 32:
		var draft := WeaponLabRandomizer.roll(source, {}, rng)
		var other := WeaponLabRandomizer.roll(source, {}, replay)
		assert_eq(draft.to_dict(), other.to_dict(), "roll %d" % i)
		assert_ne(draft.to_dict(), source.to_dict())
		assert_eq(draft.validate(), [])
		var installed := WeaponLabConfig.build_from_config(draft, 1)
		assert_eq(installed.archetype_id, draft.archetype_id)
		assert_eq(installed.evolution_ids, draft.evolution_ids)
		primaries[draft.primary] = true
		identities[draft.archetype_id] = true
		for id in draft.evolution_ids:
			evolutions[id] = true
		for id in draft.upgrade_ids:
			var card := WeaponLabConfig.registry().get_def(id)
			assert_eq(card.archetype_id, &"", "identity choices belong to their own rows")
			if card.modifier_id != &"":
				assert_has(installed.upgrade_ids, id)
				modifiers[id] = true
		source = draft
	assert_gt(primaries.size(), 4)
	assert_gt(identities.size(), 3)
	assert_gt(evolutions.size(), 1)
	assert_gt(modifiers.size(), 1)


func test_each_editor_lock_keeps_exact_ids_order_and_multiplicity() -> void:
	var source := _evolved()
	var before := source.to_dict()
	var rng := SeededRng.new(42)
	for row: StringName in ROWS:
		var key: String = ROWS[row]
		var draft := WeaponLabRandomizer.roll(source, {row: true}, rng)
		assert_eq(draft.validate(), [], row)
		assert_eq(draft.to_dict()[key], before[key], row)
		assert_ne(draft.to_dict(), before, row)
		assert_eq(source.to_dict(), before, "source after locking %s" % row)


func test_only_the_unlocked_row_changes_even_when_locked_rows_are_empty() -> void:
	var source := WeaponLabConfig.default_build(0)
	var rng := SeededRng.new(93)
	for row: StringName in ROWS:
		if row == &"evolution":
			continue  # No identity on the default build.
		var draft := WeaponLabRandomizer.roll(source, _locked_except(row), rng)
		assert_eq(draft.validate(), [], row)
		var expected := source.to_dict()
		var key: String = ROWS[row]
		assert_ne(draft.to_dict()[key], expected[key], row)
		expected[key] = draft.to_dict()[key]
		assert_eq(draft.to_dict(), expected, row)


func test_all_locked_returns_a_deep_copy_without_advancing_rng() -> void:
	var source := _evolved()
	var before := source.to_dict()
	var rng := SeededRng.new(47)
	var locks := _locked_except()
	var draft := WeaponLabRandomizer.roll(source, locks, rng)
	assert_ne(draft, source)
	assert_eq(draft.to_dict(), before)
	assert_eq(locks, _locked_except())
	assert_eq(rng.randf(), SeededRng.new(47).randf())
	draft.absorbed.clear()
	draft.infused.clear()
	draft.weave_layers.clear()
	draft.upgrade_ids.clear()
	draft.evolution_ids.clear()
	assert_eq(source.to_dict(), before)


func test_locked_evolutions_retain_compatible_identity_and_selected_families() -> void:
	var source := _evolved()
	var rng := SeededRng.new(12)
	var weaves := {}
	for i in 8:
		var draft := WeaponLabRandomizer.roll(source, {"evolution": true}, rng)
		assert_eq(draft.validate(), [])
		assert_eq(draft.archetype_id, source.archetype_id)
		assert_eq(draft.evolution_ids, source.evolution_ids)
		var prepared := WeaponLabConfig.build_from_config(draft, 0, false)
		for id in source.evolution_ids:
			assert_true(ArchetypeEvolutionPolicy.missing(prepared, source.archetype_id, id).is_empty())
		weaves[str(draft.weave_layers)] = true
	assert_gt(weaves.size(), 1)
	var blocked := WeaponLabRandomizer.roll(source, _locked_except(&"archetype"), rng)
	assert_ne(blocked, source)
	assert_eq(blocked.to_dict(), source.to_dict())


func test_evolution_only_roll_needs_real_prerequisites_and_respects_single_selection() -> void:
	var source := WeaponLabConfig.default_build(1)
	source.archetype_id = &"solar_lance"
	source.weave_layers.assign([&"shock", &"explode"])
	var locks := _locked_except(&"evolution")
	var rng := SeededRng.new(18)
	var blocked := WeaponLabRandomizer.roll(source, locks, rng)
	assert_ne(blocked, source)
	assert_eq(blocked.to_dict(), source.to_dict())
	source.upgrade_ids.append(&"family_beam_to_pulses")
	var draft := WeaponLabRandomizer.roll(source, locks, rng)
	assert_eq(draft.validate(), [])
	assert_eq(draft.evolution_ids.size(), 1)
	assert_true(source.evolution_ids.is_empty())


func test_locked_fusion_bank_keeps_capacity_when_only_upgrades_can_change() -> void:
	var source := WeaponLabConfig.default_build(0)
	source.absorbed.assign([&"arc", &"double", &"shot", &"ripple"])
	source.upgrade_ids.assign([&"fusion_reactor", &"fusion_reactor"])
	assert_eq(source.validate(), [])
	var rng := SeededRng.new(81)
	for i in 4:
		var draft := WeaponLabRandomizer.roll(source, _locked_except(&"upgrades"), rng)
		assert_eq(draft.validate(), [])
		assert_eq(draft.absorbed, source.absorbed)
		assert_gte(draft.rules().i("fusion_slots"), draft.absorbed.size())
		assert_ne(draft.upgrade_ids, source.upgrade_ids)


func test_locked_weave_rejects_implicit_layer_collisions() -> void:
	var source := WeaponLabConfig.default_build(0)
	source.weave_layers.assign([&"beam", &"burst", &"homing", &"homing", &"homing"])
	assert_eq(source.validate(), [])
	var rng := SeededRng.new(207)
	for i in 6:
		var draft := WeaponLabRandomizer.roll(source, _locked_except(&"primary"), rng)
		assert_eq(draft.validate(), [])
		assert_eq(draft.weave_layers, source.weave_layers)
		assert_ne(draft.primary, source.primary)
		assert_ne(draft.primary, &"shot", "spread would exceed the pattern cap")


func test_no_live_provider_never_rolls_an_identity_or_evolution_card() -> void:
	WeaponLabConfig.clear_archetype_provider()
	var source := WeaponLabConfig.default_build(0)
	var rng := SeededRng.new(4)
	for i in 6:
		var draft := WeaponLabRandomizer.roll(source, {}, rng)
		assert_eq(draft.archetype_id, &"")
		assert_eq(draft.evolution_ids, [])
		assert_eq(draft.validate(), [])
		assert_ne(draft.to_dict(), source.to_dict())


func test_impossible_invalid_lock_does_not_return_a_partial_reroll() -> void:
	var source := WeaponLabConfig.default_build(0)
	source.primary = &"unknown_id"
	var draft := WeaponLabRandomizer.roll(source, _locked_except(&"missile"), SeededRng.new(4))
	assert_ne(draft, source)
	assert_eq(draft.to_dict(), source.to_dict())
