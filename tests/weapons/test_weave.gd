extends GutTest
## Weave: orthogonal layers merge with caps, elements react, and the sim
## stays inside the projectile and recursion caps. Live damage is on
## (LayerBalance.LIVE_SCALE) in a normal run, including these checks.

var combat: CombatSpace
var world: WorldContext
var root: Node2D
var damage := {}
var _booted := false


func after_each() -> void:
	LayerBalance.forced_scale = -1.0
	WeaveMods.clear_all()
	if not _booted:
		return
	for e in world.enemies:
		e.free()
	world.enemies.clear()
	combat.dispose()
	_booted = false


func _boot() -> void:
	combat = CombatSpace.new()
	root = add_child_autofree(Node2D.new())
	world = WorldContext.new()
	world.combat = combat
	world.spawn_root = root
	world.bounds = Rect2(0, 0, 1280, 720)
	damage = {}
	world.damage_handler = func(hb: Hitbox, amount: float, _at: Vector2) -> void:
		var e := hb.entity()
		if e != null:
			damage[e.serial] = float(damage.get(e.serial, 0.0)) + amount
	_booted = true


func _enemy(at: Vector2, serial: int) -> Entity:
	var e := EnemyFactory.build(load("res://data/enemies/spinner.tres"), at)
	e.serial = serial
	root.add_child(e)
	for hb in e.get_components(Hitbox):
		(hb as Hitbox).attach(combat)
	world.enemies.append(e)
	return e


func _stack(ids: Array) -> LayerStack:
	var stack := LayerStack.new()
	for id in ids:
		stack.add_layer(StringName(id))
	return stack


func _stack_with_capsules() -> LayerStack:
	var stack := LayerStack.new()
	stack.merge_weapon(&"shot")
	for id in WeaveMods.from_capsules:
		stack.add_layer(id)
	return stack


func _fire(sim: LayerSim, stack: LayerStack, origin: Vector2 = Vector2(80, 360)) -> void:
	sim.on_shot(origin, stack, 4.0, 1.0)


# --- Content -----------------------------------------------------------------


func test_catalog_meets_the_layer_counts() -> void:
	assert_gte(LayerLibrary.ids_of_kind(LayerDef.Kind.PATTERN).size(), 8)
	assert_gte(LayerLibrary.ids_of_kind(LayerDef.Kind.BEHAVIOR).size(), 8)
	assert_gte(LayerLibrary.ids_of_kind(LayerDef.Kind.ELEMENT).size(), 6)
	assert_gte(LayerLibrary.ids_of_kind(LayerDef.Kind.TRIGGER).size(), 6)
	assert_gte(LayerLibrary.reactions().size(), 12)
	assert_gte(LayerLibrary.combos().size(), 12)


func test_every_layer_reaction_combo_and_mod_has_a_tutorial_line() -> void:
	for id in LayerLibrary.layer_ids():
		var text := LayerLibrary.describe(StringName(id))
		assert_gt(text.length(), 8, "%s blurb" % id)
	for reaction in LayerLibrary.reactions():
		assert_gt(reaction.blurb.length(), 8, "%s blurb" % reaction.id)
		assert_ne(LayerLibrary.describe(reaction.id), "", reaction.id)
		assert_eq(LayerLibrary.layer(reaction.a).kind, LayerDef.Kind.ELEMENT)
		assert_eq(LayerLibrary.layer(reaction.b).kind, LayerDef.Kind.ELEMENT)
	for combo in LayerLibrary.combos():
		assert_gte(combo.requires.size(), 2, combo.id)
		assert_gt(combo.tagline.length(), 8, combo.id)
		for need in combo.requires:
			assert_not_null(LayerLibrary.layer(StringName(need)), "%s needs %s" % [combo.id, need])
	for mod in LayerLibrary.mods():
		var def := mod as LayerModDef
		assert_gt(def.blurb.length(), 8, def.id)
		for grant in def.grants:
			assert_not_null(LayerLibrary.layer(StringName(grant)), def.id)


func test_every_weapon_and_essence_binds_real_layers() -> void:
	for id in WeaponLibrary.ids():
		var bind := LayerLibrary.layers_for_weapon(StringName(id))
		assert_not_null(LayerLibrary.layer(bind.pattern), "%s pattern" % id)
	for id in FusionLibrary.essence_ids():
		var bind := LayerLibrary.essence_bind(StringName(id))
		assert_not_null(bind, "essence %s has a bind" % id)


func test_burn_and_poison_combust_and_shock_and_freeze_shatter() -> void:
	var burn := _stack(["burn", "poison"])
	var names: Array[StringName] = []
	for reaction in burn.reactions():
		names.append(reaction.id)
	assert_has(names, &"combust")
	var cold := _stack(["shock", "freeze"])
	names.clear()
	for reaction in cold.reactions():
		names.append(reaction.id)
	assert_has(names, &"shatter")


func test_named_combo_and_unnamed_mix_both_work() -> void:
	var named := _stack(["spread", "pierce", "burn"])
	assert_eq(named.combo().id, &"sun_lance")
	assert_gt(named.tutorial_lines().size(), 2)
	var mix := _stack(["mine", "fork"])
	assert_null(mix.combo())
	assert_false(mix.is_empty())
	assert_gt(mix.compact().length(), 0)


func test_stacking_caps_and_pattern_keeps_the_first() -> void:
	var stack := LayerStack.new()
	for _i in 5:
		stack.add_layer(&"pierce")
	assert_eq(stack.stacks_of(&"pierce"), LayerLibrary.layer(&"pierce").stack_cap)
	stack.add_layer(&"bounce")
	stack.add_layer(&"homing")
	stack.add_layer(&"split")
	stack.add_layer(&"chain")
	assert_eq(stack.ids_of(LayerDef.Kind.BEHAVIOR).size(), LayerBalance.BEHAVIOR_CAP)
	assert_eq(stack.stacks_of(&"pierce"), 0, "the oldest behavior drops out")
	var patterns := LayerStack.new()
	patterns.add_layer(&"spread")
	patterns.add_layer(&"beam")
	patterns.add_layer(&"orbit")
	var ids := patterns.ids_of(LayerDef.Kind.PATTERN)
	assert_eq(ids.size(), 2)
	assert_eq(ids[0], &"spread", "the first pattern stays")
	assert_eq(ids[1], &"orbit", "a third pattern replaces the second")


func test_merging_two_weapons_and_slotting_a_mod() -> void:
	var stack := LayerStack.new()
	stack.merge_weapon(&"shot")
	var missile := LayerStack.new()
	missile.merge_weapon(&"missile")
	stack.merge(missile)
	assert_gte(stack.stacks_of(&"spread"), 1)
	assert_gte(stack.stacks_of(&"bounce"), 1)
	assert_gte(stack.stacks_of(&"homing"), 1)
	assert_gte(stack.stacks_of(&"explode"), 1)
	stack.slot_mod(&"burn_chip")
	stack.add_layer(&"pierce")
	assert_eq(stack.combo().id, &"sun_lance")
	assert_eq(LayerLibrary.mod_for_upgrade(&"arc_coil").id, &"shock_coil")


func test_save_roundtrip_ignores_unknown_ids_and_keys() -> void:
	var stack := _stack(["spread", "spread", "burn"])
	var data := stack.to_dict()
	data["future"] = {"nope": true}
	var restored := LayerStack.new()
	restored.from_dict(data)
	assert_eq(restored.stacks_of(&"spread"), 2)
	assert_eq(restored.stacks_of(&"burn"), 1)
	var empty := LayerStack.new()
	empty.from_dict({})
	assert_true(empty.is_empty())
	var junk := LayerStack.new()
	junk.from_dict({"v": 99, "layers": ["not_a_layer:4", 12]})
	assert_true(junk.is_empty())


func test_absorbed_gun_merges_into_the_core_weave() -> void:
	var core := FusionCore.new()
	core.observe(&"shot", &"", 2)
	core.observe(&"laser", &"", 2)
	core.infuse(&"arc")
	var built := WeavePresenter.new()._build(core)
	assert_gte(built.stacks_of(&"beam"), 1)
	assert_gte(built.stacks_of(&"spread"), 1)
	assert_gte(built.stacks_of(&"shock"), 1)
	assert_gte(built.stacks_of(&"lightning"), 1)


func test_live_scale_is_on_for_a_normal_run() -> void:
	assert_gt(LayerBalance.LIVE_SCALE, 0.0)
	assert_almost_eq(LayerBalance.live_scale(), LayerBalance.LIVE_SCALE, 0.0001)
	LayerBalance.forced_scale = 1.0
	assert_almost_eq(LayerBalance.live_scale(), 1.0, 0.0001)
	var parsed := CliArgs.parse(PackedStringArray(["--weave-live", "--weave=sun_lance"]))
	assert_true(bool(parsed.weave_live))
	assert_eq(String(parsed.weave), "sun_lance")


func test_capsules_and_drafts_assemble_several_combos() -> void:
	WeaveMods.clear_all()
	var seen: Array[StringName] = []
	var steps := WeaveMods.CAPSULES_PER_LAYER * WeaveMods.CAPSULE_LAYERS.size()
	for _i in steps:
		WeaveMods._on_pickup(&"capsule", Vector2.ZERO)
		var named := _stack_with_capsules().combo()
		if named != null and not seen.has(named.id):
			seen.append(named.id)
	assert_gte(seen.size(), 3, "combos walked: %s" % str(seen))
	WeaveMods._on_pickup(&"medal", Vector2.ZERO)
	WeaveMods._on_pickup(&"bomb", Vector2.ZERO)
	assert_eq(WeaveMods.from_capsules.size(), WeaveMods.CAPSULE_LAYERS.size())
	var plain := UpgradeDef.new()
	plain.id = &"steady_hands"
	var coil := UpgradeDef.new()
	coil.id = &"arc_coil"
	WeaveMods._on_upgrades([plain, coil])
	assert_eq(WeaveMods.from_upgrades.size(), 1)
	assert_false(WeaveMods.from_drafts.is_empty(), "a draft with no mod still slots a layer")
	var with_draft := _stack_with_capsules()
	for id in WeaveMods.from_drafts:
		with_draft.add_layer(id)
	assert_false(with_draft.is_empty())


func test_weapon_mod_step_names_the_weave() -> void:
	var layout := load("res://data/power_bar/classic.tres") as PowerBarDef
	var slot := TutorialCatalog.first_mod_slot(layout)
	var body := TutorialCatalog.mod_step_body(slot)
	assert_string_contains(body, "Missile")
	assert_string_contains(body, "{power}")
	assert_string_contains(body, LayerLibrary.describe(&"spread"))
	assert_string_contains(body, "Homing")
	assert_string_contains(body, "Explode")
	assert_string_contains(TutorialCatalog.mod_hint(slot), LayerLibrary.describe(&"spread"))


func test_weave_bar_is_centered_and_clear_of_the_hud() -> void:
	var view := Vector2(1280, 720)
	var layout := HudLayoutDef.new()
	assert_almost_eq(layout.power_bar_rect.get_center().x, view.x * 0.5, 0.5, "power bar is centered")
	for chips in [1, 4, 8, 12]:
		var bar := WeaveBarLayout.bar_rect(view, chips)
		assert_almost_eq(bar.get_center().x, view.x * 0.5, 0.5, "weave bar is centered")
		assert_true(WeaveBarLayout.clear_of(view, chips), "chips %d overlap the HUD" % chips)


func test_leech_restores_health_up_to_max() -> void:
	var health := Health.new()
	health.max_hp = 10.0
	health.hp = 4.0
	assert_almost_eq(health.heal(3.0), 3.0, 0.001)
	assert_almost_eq(health.hp, 7.0, 0.001)
	assert_almost_eq(health.heal(9.0), 3.0, 0.001)
	assert_almost_eq(health.hp, 10.0, 0.001)
	health.is_dead = true
	assert_almost_eq(health.heal(1.0), 0.0, 0.001)
	health.free()


# --- Sim ----------------------------------------------------------------------


func test_burn_deals_damage_over_time() -> void:
	_boot()
	_enemy(Vector2(200, 360), 1)
	var sim := LayerSim.new()
	var stack := _stack(["spread", "burn"])
	_fire(sim, stack)
	for _i in 40:
		sim.tick(1.0 / 60.0, world, 1.0)
	var after_hit := sim.damage_dealt
	assert_gt(after_hit, 0.0, "the shot connects")
	for _i in 30:
		sim.tick(1.0 / 60.0, world, 1.0)
	assert_gt(sim.damage_dealt, after_hit, "burn keeps dealing damage")


func test_combust_and_shatter_fire_on_contact() -> void:
	_boot()
	_enemy(Vector2(200, 360), 1)
	var combust := LayerSim.new()
	_fire(combust, _stack(["spread", "burn", "poison"]))
	for _i in 40:
		combust.tick(1.0 / 60.0, world, 1.0)
	assert_has(combust.reaction_ids, &"combust")
	var shatter := LayerSim.new()
	_fire(shatter, _stack(["spread", "shock", "freeze"]))
	for _i in 40:
		shatter.tick(1.0 / 60.0, world, 1.0)
	assert_has(shatter.reaction_ids, &"shatter")


func test_explode_splashes_a_neighbour_and_leech_records_healing() -> void:
	_boot()
	_enemy(Vector2(200, 360), 1)
	_enemy(Vector2(230, 360), 2)
	var sim := LayerSim.new()
	_fire(sim, _stack(["spread", "explode", "leech"]))
	for _i in 40:
		sim.tick(1.0 / 60.0, world, 1.0)
	assert_gt(float(damage.get(2, 0.0)), 0.0, "the neighbour is inside the blast")
	assert_gt(sim.leech, 0.0, "leech stores a heal")


func test_projectile_cap_and_recursion_hold() -> void:
	_boot()
	_enemy(Vector2(200, 360), 1)
	var flooded := LayerSim.new()
	var wide := _stack(["wave", "fork", "fork"])
	for _i in 20:
		_fire(flooded, wide)
	assert_lte(flooded.live_count, LayerBalance.MAX_PROJECTILES)
	assert_lte(flooded.peak_live, LayerBalance.MAX_PROJECTILES)
	var splitting := LayerSim.new()
	_fire(splitting, _stack(["spread", "split", "split", "spawn"]))
	for _i in 45:
		splitting.tick(1.0 / 60.0, world, 1.0)
	assert_lte(splitting.peak_live, LayerBalance.MAX_PROJECTILES)
	assert_lte(splitting.max_depth_seen, LayerBalance.MAX_RECURSION)
	assert_eq(splitting.live_count <= LayerBalance.MAX_PROJECTILES, true)


func test_fuzz_random_layers_stay_bounded() -> void:
	_boot()
	_enemy(Vector2(220, 360), 1)
	_enemy(Vector2(420, 300), 2)
	var rng := SeededRng.new(404)
	var ids: Array = LayerLibrary.layer_ids()
	for _trial in 30:
		var stack := LayerStack.new()
		var pulls := rng.randi_range(2, 10)
		for _k in pulls:
			stack.add_layer(StringName(rng.pick(ids)))
		var sim := LayerSim.new()
		var shots := rng.randi_range(1, 6)
		for _s in shots:
			sim.on_shot(Vector2(60, 360), stack, 3.0, 1.0)
		var steps := rng.randi_range(4, 18)
		for _t in steps:
			sim.tick(1.0 / 60.0, world, 1.0)
			assert_lte(sim.live_count, LayerBalance.MAX_PROJECTILES)
		assert_lte(sim.peak_live, LayerBalance.MAX_PROJECTILES)
		assert_lte(sim.max_depth_seen, LayerBalance.MAX_RECURSION)
		assert_gte(sim.damage_dealt, 0.0)
