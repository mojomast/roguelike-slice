extends GutTest


func test_twelve_identities_have_live_routes_definitions_and_registry_cards() -> void:
	var ids := ArchetypeAdmission.ids()
	var registry := UpgradeRegistry.load_dir()
	assert_eq(ids.size(), 12)
	assert_eq(WeaponSystem.supported_archetypes().size(), 12)
	for id in ids:
		var card := registry.get_def(StringName("archetype_%s" % id))
		assert_not_null(card, String(id))
		if card == null:
			continue
		var build := WeaponBuild.new()
		assert_true(build.install(card), String(id))
		assert_eq(build.archetype_id, id)
		var rack := WeaponRack.new()
		rack.slots[0] = build
		var executor := ArchetypeExecutor.new()
		executor.bind_rack(rack, 17)
		assert_not_null(executor.behaviour_for(0), "real runtime constructs %s" % id)
		executor.close(&"test")
	assert_false(ArchetypeAdmission.permits(&"unknown_identity"))


func test_seeded_campaign_offers_every_identity_and_excludes_unowned_evolutions() -> void:
	var registry := UpgradeRegistry.load_dir()
	var seen: Dictionary = {}
	for seed in 24:
		var run := RunState.new(seed)
		run.variety_seed = seed
		for sector in 5:
			run.sector = sector
			for card in run.roll_draft(registry):
				assert_eq(card.evolution_id, &"", "unowned evolution is never offered")
				if card.archetype_id != &"":
					seen[card.archetype_id] = true
	for id in ArchetypeAdmission.ids():
		assert_has(seen, id)


func test_lab_admission_matches_runtime_and_rejects_unrouted_provider_rows() -> void:
	WeaponLabConfig.set_archetype_provider(WeaponSystem.supported_archetypes)
	assert_eq(WeaponLabConfig.archetype_catalog().size(), 12)
	for id in ArchetypeAdmission.ids():
		assert_true(WeaponLabConfig.archetype_supported(id))
	WeaponLabConfig.set_archetype_provider(func() -> Array[Dictionary]:
		return [{"id": &"unrouted_fake", "display_name": "Fake"}])
	assert_true(WeaponLabConfig.archetype_catalog().is_empty())
	WeaponLabConfig.clear_archetype_provider()
