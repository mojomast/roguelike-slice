extends GutTest


func before_each() -> void:
	WeaponLabConfig.set_archetype_provider(WeaponSystem.supported_archetypes)


func after_each() -> void:
	WeaponLabConfig.clear_archetype_provider()


func test_lab_editor_gates_locked_evolution_then_installs_real_cards() -> void:
	var cfg := WeaponLabConfig.default_build(0)
	var editor := WeaponLabBuildEditor.new()
	add_child_autofree(editor)
	editor.setup(cfg, 0)
	editor.open_dropdown(&"archetype")
	editor.activate_option(&"mirror_engine")
	editor.open_dropdown(&"evolution")
	editor.activate_option(&"parallax_choir")
	assert_true(cfg.evolution_ids.is_empty())
	assert_false(editor.current_message().is_empty())
	editor.close_dropdown()
	editor.open_dropdown(&"weave")
	editor.activate_option(&"homing")
	editor.activate_option(&"explode")
	editor.close_dropdown()
	editor.open_dropdown(&"evolution")
	editor.activate_option(&"parallax_choir")
	assert_eq(cfg.evolution_ids, [&"parallax_choir"])
	assert_eq(cfg.validate(), [])
	var build := WeaponLabConfig.build_from_config(cfg, 0)
	assert_eq(build.evolution_ids, cfg.evolution_ids)
	assert_has(build.upgrade_ids, &"archetype_mirror_engine")
	assert_has(build.upgrade_ids, &"archetype_mirror_engine_parallax_choir")
	for row in editor._entries_for(&"upgrades"):
		assert_eq(WeaponLabConfig.registry().get_def(row.id).archetype_id, &"")


func test_lab_rejects_conflicting_single_selections_and_foreign_evolution_cards() -> void:
	var cfg := WeaponLabConfig.default_build(1)
	cfg.archetype_id = &"solar_lance"
	cfg.weave_layers.assign([&"shock", &"explode"])
	cfg.upgrade_ids.assign([&"family_beam_to_pulses"])
	cfg.evolution_ids.assign([&"heliocentric_oath"])
	assert_eq(cfg.validate(), [])
	var build := WeaponLabConfig.build_from_config(cfg, 1)
	assert_eq(build.evolution_ids, [&"heliocentric_oath"])
	assert_has(build.upgrade_ids, &"family_beam_to_pulses")
	assert_has(build.upgrade_ids, &"archetype_solar_lance_heliocentric_oath")
	cfg.evolution_ids.append(&"corona_requiem")
	assert_false(cfg.validate().is_empty())
	cfg.evolution_ids.clear()
	cfg.upgrade_ids.append(&"archetype_mirror_engine_parallax_choir")
	assert_false(cfg.validate().is_empty())
	assert_true(WeaponLabConfig.build_from_config(cfg, 1).evolution_ids.is_empty())
