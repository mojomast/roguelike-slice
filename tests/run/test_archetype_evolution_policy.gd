extends GutTest

var registry: UpgradeRegistry


func before_each() -> void:
	registry = UpgradeRegistry.load_dir()


func _solar() -> WeaponBuild:
	var build := WeaponBuild.new()
	assert_true(build.install(registry.get_def(&"archetype_solar_lance")))
	build.from_capsules.assign([&"burn", &"explode"])
	assert_true(build.install(registry.get_def(&"family_explosions_to_fields")))
	return build


func test_every_evolution_has_a_real_registry_card_and_no_synthetic_id() -> void:
	var count := 0
	for folder in ["res://data/archetypes", "res://data/archetypes_pending"]:
		for definition in ArchetypeLibrary.load_dir(folder).all():
			for row in definition.evolutions:
				var id := StringName(row["id"])
				var card := registry.get_def(ArchetypeEvolutionPolicy.card_id(definition.id, id))
				assert_not_null(card, "%s/%s" % [definition.id, id])
				if card == null:
					continue
				assert_eq(card.archetype_id, definition.id)
				assert_eq(card.evolution_id, id)
				assert_false(card.stackable)
				assert_true(card.resource_path.begins_with("res://data/upgrades/"))
				count += 1
	assert_eq(count, 24)


func test_evolution_offer_requires_owned_matching_archetype_and_selected_family_plan() -> void:
	var build := _solar()
	var card := registry.get_def(&"archetype_solar_lance_heliocentric_oath")
	assert_true(ArchetypeEvolutionPolicy.can_install(build, card))
	# Raw burn ownership remains, but explicit selection removes the element.
	build.set_modifier_picks([{"family": &"transformation", "id": &"explosions_to_fields"}])
	assert_has(build.from_capsules, &"burn")
	assert_false(ArchetypeEvolutionPolicy.can_install(build, card))
	assert_false(build.install(card))
	assert_false(build.upgrade_ids.has(card.id))
	assert_false(ArchetypeEvolutionPolicy.can_install(WeaponBuild.new(), card))


func test_evolution_policy_is_seeded_reproducible_without_consuming_run_rng() -> void:
	var run := RunState.new(17)
	run.variety_seed = 17
	run.rack.slots[1] = _solar()
	var before := run._draft_rng._rng.state
	var first := ArchetypeEvolutionPolicy.offer(run, registry)
	assert_not_null(first)
	for repeat in 5:
		assert_eq(ArchetypeEvolutionPolicy.offer(run, registry).id, first.id)
	assert_eq(run._draft_rng._rng.state, before)
	registry.banish(first.id)
	for card in ArchetypeEvolutionPolicy.eligible(run, registry):
		assert_ne(card.id, first.id)


func test_real_evolution_card_survives_json_and_unowned_saved_selection_is_rejected() -> void:
	var build := _solar()
	var card := registry.get_def(&"archetype_solar_lance_heliocentric_oath")
	assert_true(build.install(card))
	assert_has(build.evolution_ids, &"heliocentric_oath")
	var parsed: Dictionary = JSON.parse_string(JSON.stringify(build.to_dict()))
	var restored := WeaponBuild.new()
	restored.from_dict(parsed, registry)
	assert_has(restored.upgrade_ids, card.id)
	assert_eq(restored.evolution_ids, build.evolution_ids)
	(parsed["upgrade_ids"] as Array).erase(String(card.id))
	restored.from_dict(parsed, registry)
	assert_true(restored.evolution_ids.is_empty(), "A serialized selection is not card ownership")
	assert_eq(restored.archetype_id, &"solar_lance")


func test_old_save_without_evolution_metadata_keeps_base_identity() -> void:
	var build := _solar()
	var data := build.to_dict()
	data.erase("evolution_ids")
	var restored := WeaponBuild.new()
	restored.from_dict(data, registry)
	assert_eq(restored.archetype_id, &"solar_lance")
	assert_true(restored.evolution_ids.is_empty())


func test_classic_and_rare_boosted_drafts_exclude_all_identity_content() -> void:
	for n in 30:
		var run := RunState.new(n)
		if n % 2 == 0:
			run.active_route = RunState.RouteNode.new()
			run.active_route.rarity_bonus = 2.0
		for card in run.roll_draft(registry):
			assert_eq(card.archetype_id, &"")
			assert_eq(card.modifier_id, &"")


func test_real_card_gate_rejects_forged_key_and_unselected_trigger_on_parked_build() -> void:
	var run := RunState.new(13)
	var build := run.rack.slots[1]
	var card := registry.get_def(&"archetype_mirror_engine_parallax_choir")
	build.from_capsules.assign([&"homing", &"explode"])
	assert_false(build.install(card))
	assert_true(build.install(registry.get_def(&"archetype_mirror_engine")))
	assert_true(ArchetypeEvolutionPolicy.eligible(run, registry).has(card))
	build.set_modifier_picks([{"family": &"movement", "id": &"homing"}])
	assert_false(build.can_install(card), "unselected raw trigger is insufficient")
	assert_false(ArchetypeEvolutionPolicy.eligible(run, registry).has(card))
	assert_true(BuildShowcase.comparison(build, card).contains("Trigger"))
	build.set_modifier_picks([])
	assert_true(build.can_install(card))
	var forged := card.duplicate() as UpgradeDef
	forged.id = &"not_a_card"
	assert_false(build.install(forged))
	assert_true(build.install(card))
	assert_false(build.install(card))
	assert_false(ArchetypeEvolutionPolicy.eligible(run, registry).has(card))
