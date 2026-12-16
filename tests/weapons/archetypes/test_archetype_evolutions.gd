extends GutTest

var registry := UpgradeRegistry.load_dir()


func _equip(build: WeaponBuild, id: StringName) -> void:
	build.from_capsules.assign([&"spread", &"homing", &"shock", &"explode"])
	assert_true(build.install(registry.get_def(StringName("archetype_%s" % id))))
	assert_true(build.install(registry.get_def(&"family_movement_to_energy")))


func test_every_definition_configures_its_evolutions_with_single_or_set_semantics() -> void:
	for id in ArchetypeAdmission.ids():
		var rack := WeaponRack.new()
		var build := rack.current()
		_equip(build, id)
		var executor := ArchetypeExecutor.new()
		executor.bind_rack(rack, 9)
		var expected: Array[StringName] = []
		for row in ArchetypeAdmission.definition(id).evolutions:
			var card := registry.get_def(ArchetypeEvolutionPolicy.card_id(id, row.id))
			var revision := build.identity_revision
			assert_true(build.install(card), String(row.id))
			assert_gt(build.identity_revision, revision)
			if id in [&"mirror_engine", &"solar_lance"]:
				expected.clear()
			expected.append(row.id)
			assert_eq(build.evolution_ids, expected)
			var saved := executor.snapshot()
			assert_true(ArchetypeRuntimeCatalog.snapshot_evolutions_match(id, saved.states[0], expected))
		executor.close(&"test")


func test_unknown_or_ineligible_evolution_is_rejected_and_old_saves_load_without_it() -> void:
	var build := WeaponBuild.new()
	_equip(build, &"mirror_engine")
	var data := build.to_dict()
	data.evolution_ids = ["unknown", "parallax_choir"]
	var restored := WeaponBuild.new()
	restored.from_dict(data, registry)
	assert_true(restored.evolution_ids.is_empty(), "no ownership from untrusted evolution list")
	data.upgrade_ids.append("archetype_mirror_engine_parallax_choir")
	data.modifier_picks = [{"id": "spread", "family": "delivery"}]
	restored.from_dict(data, registry)
	assert_true(restored.evolution_ids.is_empty(), "wrong family selection")
	restored.from_dict({"upgrade_ids": []}, registry)
	assert_eq(restored.archetype_id, &"")
	assert_true(restored.evolution_ids.is_empty())
	assert_true(restored.mechanic_state.is_empty())


func test_evolution_cards_restore_through_registry_and_survive_swap_and_save() -> void:
	for id in ArchetypeAdmission.ids():
		var run := RunState.new(72)
		var build := run.rack.slots[1]
		_equip(build, id)
		var row := ArchetypeAdmission.definition(id).evolutions.front() as Dictionary
		var key := ArchetypeEvolutionPolicy.card_id(id, row.id)
		assert_true(build.install(registry.get_def(key)))
		assert_true(run.rack.commit_swap(FusionCore.new(), ""))
		WeaponRack.rebind(run)
		var saved := RunSnapshot.from_json(RunSnapshot.to_json(RunSnapshot.capture(run)))
		var loaded := RunSnapshot.restore(saved)
		assert_not_null(loaded, str(RunSnapshot.last_errors))
		assert_eq(loaded.rack.active, 1)
		assert_eq(loaded.rack.current().archetype_id, id)
		assert_eq(loaded.rack.current().evolution_ids, [row.id])
		assert_eq(loaded.upgrade_ids.count(key), 1)
		assert_eq(loaded.upgrades.back().id, key)
