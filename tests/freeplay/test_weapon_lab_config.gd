extends GutTest
## WI-FREEPLAY config/catalog contract: every live WeaponDef is offered,
## invalid ids fail predictably, caps follow real RuleSet values, temporary
## sandbox patches do not leak into builds, and unsupported archetypes are
## never offered as playable.


func before_each() -> void:
	WeaponLabConfig.clear_archetype_provider()


func after_each() -> void:
	WeaponLabConfig.clear_archetype_provider()


func _names(values: Array) -> Array[StringName]:
	var out: Array[StringName] = []
	for value in values:
		out.append(StringName(String(value)))
	return out


func _ids(entries: Array[Dictionary]) -> Array[StringName]:
	var out: Array[StringName] = []
	for entry in entries:
		out.append(StringName(String(entry.get("id", ""))))
	return out


func test_catalog_enumerates_every_live_weapon_def() -> void:
	var live: Array[StringName] = []
	for raw: Variant in WeaponLibrary.ids():
		live.append(StringName(String(raw)))
	live.sort_custom(func(a: StringName, b: StringName) -> bool: return String(a) < String(b))
	var catalog := WeaponLabConfig.weapon_catalog()
	var catalog_ids := _ids(catalog)
	assert_eq(catalog_ids, live, "catalog must expose every WeaponDef in data/weapons")
	assert_gt(catalog.size(), 0)
	for entry in catalog:
		assert_true(bool(entry.get("playable", false)), "live WeaponDefs are playable")
		assert_true(String(entry.get("description", "")) != "", "weapon has a description")
		assert_true(WeaponLibrary.get_weapon(StringName(String(entry["id"]))) != null)
	var missiles := WeaponLabConfig.missile_catalog()
	assert_gt(missiles.size(), 0)
	for entry in missiles:
		assert_eq(int(entry["kind"]), WeaponDef.Kind.MISSILE, "missile catalog only has missiles")
		assert_true(catalog_ids.has(StringName(String(entry["id"]))))
	var essence_ids := _ids(WeaponLabConfig.essence_catalog())
	for raw_essence: Variant in FusionLibrary.essence_ids():
		assert_true(essence_ids.has(StringName(String(raw_essence))), "every live essence is listed")
	var layer_ids := _ids(WeaponLabConfig.layer_catalog())
	for raw_layer: Variant in LayerLibrary.layer_ids():
		assert_true(layer_ids.has(StringName(String(raw_layer))), "every live layer is listed")
	var upgrade_ids := _ids(WeaponLabConfig.upgrade_catalog())
	assert_gt(upgrade_ids.size(), 0)
	for raw_upgrade: Variant in WeaponLabConfig.registry().all():
		var def := raw_upgrade as UpgradeDef
		if def != null and def.archetype_id == &"":
			assert_true(upgrade_ids.has(def.id), "ordinary upgrade card is listed: %s" % def.id)


func test_pending_and_uninstalled_archetypes_are_never_offered() -> void:
	assert_eq(WeaponLabConfig.archetype_catalog().size(), 0, "no live installer yet")
	var upgrades := _ids(WeaponLabConfig.upgrade_catalog())
	assert_false(upgrades.has(&"archetype_mirror_engine"), "admitted but not runtime-installed is not playable")
	assert_false(upgrades.has(&"archetype_solar_lance"), "archetype card is hidden until installed")
	var pending := ArchetypeLibrary.load_dir("res://data/archetypes_pending")
	assert_eq(pending.size(), 0, "all twelve shipped identities completed admission")
	var offered := _ids(WeaponLabConfig.archetype_catalog())
	for id in pending.ids():
		assert_false(offered.has(id), "pending archetype %s is not offered" % id)
	var cfg := WeaponLabConfig.BuildConfig.new()
	cfg.primary = &"rail"
	cfg.archetype_id = &"not_an_admitted_identity"
	var errors := WeaponLabConfig.validate_build(cfg)
	assert_true(errors.size() > 0)
	assert_true(_joined(errors).contains("unsupported archetype"))


func _joined(errors: Array[String]) -> String:
	var parts := PackedStringArray()
	for err in errors:
		parts.append(err)
	return " | ".join(parts)


func provider_rows() -> Array[Dictionary]:
	var rows: Array[Dictionary] = [{
		"id": &"mirror_engine",
		"display_name": "Mirror Engine",
		"description": "Installed runtime archetype.",
		"evolutions": [
			{"id": &"parallax_choir", "display_name": "Parallax Choir", "description": "Family echoes."},
			{"id": &"silver_eventide", "display_name": "Silver Eventide", "description": "Piercing counter."},
		],
	}]
	return rows


func test_live_archetype_provider_is_the_only_operational_source() -> void:
	WeaponLabConfig.set_archetype_provider(Callable(self, "provider_rows"))
	var rows := WeaponLabConfig.archetype_catalog()
	assert_eq(rows.size(), 1)
	assert_eq(String(rows[0]["id"]), "mirror_engine")
	assert_true(bool(rows[0]["playable"]))
	assert_true(_ids(WeaponLabConfig.upgrade_catalog()).has(&"archetype_mirror_engine"))
	var cfg := WeaponLabConfig.BuildConfig.new()
	cfg.primary = &"rail"
	cfg.archetype_id = &"mirror_engine"
	cfg.weave_layers = _names([&"homing", &"explode"])
	cfg.evolution_ids = _names([&"parallax_choir"])
	assert_eq(WeaponLabConfig.validate_build(cfg).size(), 0)
	cfg.evolution_ids = _names([&"not_an_evolution"])
	var errors := WeaponLabConfig.validate_build(cfg)
	assert_true(_joined(errors).contains("unknown evolution"))
	var pending := ArchetypeLibrary.load_dir("res://data/archetypes_pending")
	for id in pending.ids():
		assert_false(_ids(rows).has(id), "provider cannot smuggle pending definitions")


func test_default_builds_are_rail_and_arc() -> void:
	var config := WeaponLabConfig.new()
	assert_eq(config.builds.size(), WeaponLabConfig.SLOT_COUNT)
	assert_eq(config.builds[0].primary, &"rail")
	assert_eq(config.builds[1].primary, &"arc")
	assert_eq(config.builds[0].missile, &"")
	assert_eq(config.builds[1].missile, &"")
	assert_eq(config.validate().size(), 0)
	var copy := config.duplicate_config()
	copy.builds[0].primary = &"shot"
	copy.builds[0].absorbed.append(&"arc")
	assert_eq(config.builds[0].primary, &"rail", "duplicate is deep for ids")
	assert_eq(config.builds[0].absorbed.size(), 0)


func test_invalid_ids_fail_predictably() -> void:
	var cfg := WeaponLabConfig.BuildConfig.new()
	cfg.primary = &"no_such_gun"
	cfg.missile = &"rail"
	cfg.absorbed = _names([&"missing_gun"])
	cfg.infused = _names([&"missing_essence"])
	cfg.weave_layers = _names([&"missing_layer"])
	cfg.upgrade_ids = _names([&"missing_card"])
	cfg.archetype_id = &"not_installed"
	var errors := WeaponLabConfig.validate_build(cfg)
	var text := _joined(errors)
	for needle in ["unknown primary weapon", "not a missile weapon", "unknown absorbed weapon",
			"unknown infused essence", "unknown weave layer", "unknown upgrade card",
			"unsupported archetype"]:
		assert_true(text.contains(needle), "error reports %s: %s" % [needle, text])
	var config := WeaponLabConfig.new()
	config.builds[0] = cfg
	assert_true(config.validate().size() >= 7)


func test_caps_follow_effective_rules_and_cards() -> void:
	var cfg := WeaponLabConfig.BuildConfig.new()
	cfg.primary = &"rail"
	cfg.absorbed = _names([&"arc", &"shot"])
	cfg.infused = _names([&"arc", &"blast"])
	cfg.weave_layers = _names([&"homing", &"pierce"])
	cfg.upgrade_ids = _names([&"heavy_rounds", &"fusion_reactor"])
	assert_eq(WeaponLabConfig.validate_build(cfg).size(), 0)
	var caps := cfg.effective_caps()
	assert_eq(int(caps["fusion_slots"]), 3, "fusion_reactor raises the absorbed cap")
	assert_eq(int(caps["max_infused"]), FusionCore.MAX_INFUSED)
	assert_almost_eq(float(caps["damage_mult"]), 1.2, 0.0001)
	assert_almost_eq(float(caps["fire_rate_mult"]), 0.9, 0.0001)
	var too_many := cfg.duplicate_config()
	too_many.upgrade_ids = _names([&"heavy_rounds"])
	too_many.absorbed = _names([&"arc", &"shot", &"double"])
	var errors := WeaponLabConfig.validate_build(too_many)
	assert_true(_joined(errors).contains("exceed fusion cap"))
	var too_many_essence := cfg.duplicate_config()
	too_many_essence.infused = _names([&"arc", &"blast", &"split"])
	assert_true(_joined(WeaponLabConfig.validate_build(too_many_essence)).contains("too many infused essences"))
	var bad_weave := cfg.duplicate_config()
	bad_weave.weave_layers = _names([&"burn", &"shock", &"freeze", &"void"])
	assert_true(_joined(WeaponLabConfig.validate_build(bad_weave)).contains("cap"))
	var dup_card := cfg.duplicate_config()
	dup_card.upgrade_ids = _names([&"heavy_rounds", &"heavy_rounds"])
	assert_true(_joined(WeaponLabConfig.validate_build(dup_card)).contains("duplicate non-stackable"))
	var stackable := cfg.duplicate_config()
	stackable.upgrade_ids = _names([&"fusion_reactor", &"fusion_reactor"])
	var stack_errors := WeaponLabConfig.validate_build(stackable)
	assert_false(_joined(stack_errors).contains("duplicate"), "stackable cards may repeat")


func test_sandbox_rule_patches_never_enter_build_upgrade_ids() -> void:
	var cfg := WeaponLabConfig.BuildConfig.new()
	cfg.primary = &"ripple"
	cfg.missile = &"missile_photon"
	cfg.upgrade_ids = _names([&"heavy_rounds"])
	var rules := cfg.rules()
	assert_eq(rules.s("shot_weapon"), "ripple")
	assert_eq(rules.s("missile_weapon"), "missile_photon")
	assert_almost_eq(rules.f("damage_mult"), 1.2, 0.0001)
	var build := WeaponLabConfig.build_from_config(cfg, 0)
	assert_eq(build.upgrade_ids, _names([&"heavy_rounds"]), "only campaign upgrade ids live on the build")
	assert_false(build.upgrade_ids.has(&"__lab_primary_slot"))
	assert_eq(build.from_capsules.size(), 0)
	assert_eq(WeaponLabConfig.registry().get_def(&"heavy_rounds").effects.size(), 2,
		"shared UpgradeDef resource is not mutated")


func test_build_from_config_copies_selections_and_preview_matches() -> void:
	var cfg := WeaponLabConfig.BuildConfig.new()
	cfg.primary = &"rail"
	cfg.missile = &"missile"
	cfg.absorbed = _names([&"arc"])
	cfg.infused = _names([&"blast"])
	cfg.weave_layers = _names([&"homing", &"burn"])
	cfg.upgrade_ids = _names([&"heavy_rounds"])
	var build := WeaponLabConfig.build_from_config(cfg, 1)
	assert_eq(build.label, "B")
	assert_eq(build.absorbed, _names([&"arc"]))
	assert_eq(build.infused, _names([&"blast"]))
	assert_eq(build.from_capsules, _names([&"homing", &"burn"]))
	assert_eq(build.recipe, _names([&"homing", &"burn"]))
	assert_eq(build.upgrade_ids, _names([&"heavy_rounds"]))
	var stack := WeaponLabConfig.weave_preview(cfg)
	assert_true(stack.stacks_of(&"homing") > 0)
	assert_true(stack.stacks_of(&"burn") > 0)
	assert_true(stack.stacks_of(&"pierce") > 0, "primary rail contributes its weave bind")
	assert_true(stack.stacks_of(&"chain") > 0, "absorbed arc contributes its weave bind")
	var summary := cfg.summary_label()
	assert_true(summary.contains("Rail"))
	assert_true(summary.contains("["))
	cfg.absorbed.clear()
	assert_eq(build.absorbed.size(), 1, "build owns copies of id lists")


func test_weave_layer_caps_and_standalone_layer_toggle() -> void:
	var cfg := WeaponLabConfig.BuildConfig.new()
	cfg.primary = &"shot"
	# shot binds spread (1 pattern). Two more patterns would exceed PATTERN_CAP=2.
	assert_eq(WeaponLabConfig.can_add_weave_layer(cfg, &"beam"), "")
	cfg.weave_layers = _names([&"beam"])
	var blocked := WeaponLabConfig.can_add_weave_layer(cfg, &"burst")
	assert_true(blocked.contains("Pattern cap"), blocked)
	# Homing has stack_cap 3; add three copies then refuse the fourth.
	var homing := WeaponLabConfig.BuildConfig.new()
	homing.primary = &"rail"
	for _i in 3:
		assert_eq(WeaponLabConfig.can_add_weave_layer(homing, &"homing"), "")
		homing.weave_layers.append(&"homing")
	assert_true(WeaponLabConfig.can_add_weave_layer(homing, &"homing").contains("stack cap"))
	assert_eq(WeaponLabConfig.validate_build(homing).size(), 0)
	homing.weave_layers.append(&"homing")
	assert_true(_joined(WeaponLabConfig.validate_build(homing)).contains("stack cap"))
