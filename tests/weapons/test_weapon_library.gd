extends GutTest


func test_every_weapon_kind_has_data_and_vfx() -> void:
	var kinds := {}
	for id in WeaponLibrary.ids():
		var w := WeaponLibrary.get_weapon(id)
		kinds[w.kind] = true
		for vfx_id in [w.muzzle_vfx, w.beam_vfx, w.impact_vfx, w.trail_vfx]:
			if vfx_id != &"":
				assert_true(VFX.has_def(vfx_id), "%s references VFX %s" % [id, vfx_id])
		if w.kind == WeaponDef.Kind.PROJECTILE:
			assert_not_null(w.pattern, "%s needs a pattern" % id)
	assert_eq(kinds.size(), WeaponDef.Kind.size(), "slice shows every weapon kind")


func test_rule_strings_name_real_weapons() -> void:
	for key in ["shot_weapon", "double_weapon", "laser_weapon", "missile_weapon"]:
		assert_not_null(WeaponLibrary.get_weapon(StringName(RuleSet.DEFAULTS[key])), key)
	for up in UpgradeRegistry.load_dir().all():
		for key in up.effects:
			if String(key).ends_with("_weapon"):
				assert_not_null(WeaponLibrary.get_weapon(StringName(up.effects[key])), "%s -> %s" % [up.id, key])
