extends GutTest
## Fusion Core: guns you power past melt into the core, fused essences fire
## as on-hit payloads, and named recipes ignite. See docs/FUSION.md.

const LAYOUT := preload("res://data/power_bar/classic.tres")

var combat: CombatSpace
var field: BulletField
var world: WorldContext
var root: Node2D
var damage := {}


func before_each() -> void:
	combat = CombatSpace.new()
	field = BulletField.new()
	field.setup(combat)
	root = add_child_autofree(Node2D.new())
	root.add_child(field)
	world = WorldContext.new()
	world.bullets = field
	world.combat = combat
	world.spawn_root = root
	damage = {}
	world.damage_handler = func(hb: Hitbox, amount: float, _at: Vector2) -> void:
		var e := hb.entity()
		damage[e.serial] = float(damage.get(e.serial, 0.0)) + amount


func after_each() -> void:
	for e in world.enemies:
		e.free()
	world.enemies.clear()
	field.dispose()
	combat.dispose()


func _enemy(at: Vector2, serial: int) -> Entity:
	var e := EnemyFactory.build(load("res://data/enemies/spinner.tres"), at)
	e.serial = serial
	root.add_child(e)
	for hb in e.get_components(Hitbox):
		(hb as Hitbox).attach(combat)
	world.enemies.append(e)
	return e


func _hitbox(e: Entity) -> Hitbox:
	return e.get_components(Hitbox)[0] as Hitbox


func _essences(ids: Array) -> Array[StringName]:
	var out: Array[StringName] = []
	for id in ids:
		out.append(StringName(id))
	return out


# --- Content contracts -------------------------------------------------------

func test_every_weapon_names_a_real_essence() -> void:
	for id in WeaponLibrary.ids():
		var w := WeaponLibrary.get_weapon(id)
		assert_not_null(FusionLibrary.essence(w.essence), "%s essence '%s' exists" % [id, w.essence])


func test_every_payload_kind_has_an_essence() -> void:
	var kinds := {}
	for id in FusionLibrary.essence_ids():
		kinds[FusionLibrary.essence(id).payload] = true
	assert_eq(kinds.size(), EssenceDef.Payload.size(), "every payload kind is used by an essence")


func test_recipes_name_real_essences_and_vfx() -> void:
	assert_gte(FusionLibrary.recipes().size(), 12)
	var overloads := 0
	for r in FusionLibrary.recipes():
		assert_gte(r.requires.size(), 2, "%s needs at least two essences" % r.id)
		for e in r.requires + r.bonus_essences:
			assert_not_null(FusionLibrary.essence(StringName(e)), "%s names essence %s" % [r.id, e])
		for fx in [r.aura_vfx, r.ignite_vfx]:
			assert_true(VFX.has_def(fx), "%s VFX %s exists" % [r.id, fx])
		if r.overload:
			overloads += 1
	assert_gt(overloads, 0, "some recipes are deliberately broken")


func test_essence_vfx_exist() -> void:
	for id in FusionLibrary.essence_ids():
		var e := FusionLibrary.essence(id)
		assert_true(VFX.has_def(e.vfx), "%s payload VFX exists" % id)
		assert_true(VFX.has_def(e.muzzle_vfx), "%s muzzle VFX exists" % id)


# --- Core ------------------------------------------------------------------------

func test_core_absorbs_the_gun_you_power_past() -> void:
	var core := FusionCore.new()
	core.observe(&"shot", &"", 2)
	assert_eq(core.absorbed.size(), 0, "a lone gun is not fused")
	core.observe(&"double", &"", 2)
	assert_eq(core.absorbed, [&"shot"] as Array[StringName])
	core.observe(&"laser", &"", 2)
	assert_eq(core.absorbed, [&"shot", &"double"] as Array[StringName])
	core.observe(&"rail", &"", 2)
	assert_eq(core.absorbed, [&"double", &"laser"] as Array[StringName], "oldest gun drops out")
	assert_eq(core.essences(), _essences(["pierce", "split", "beam"]))


func test_missile_fuses_in_and_ignites_boomstick() -> void:
	var core := FusionCore.new()
	core.observe(&"shot", &"missile", 2)
	assert_not_null(core.recipe)
	assert_eq(core.recipe.id, &"boomstick")


func test_most_specific_recipe_wins() -> void:
	var r := FusionLibrary.resolve(_essences(["pierce", "blast", "arc"]))
	assert_eq(r.id, &"omega_shotty", "three-essence recipe beats THUNDERCLAP and GAUSS STORM")
	assert_eq(FusionLibrary.resolve(_essences(["blast", "arc"])).id, &"thunderclap")
	assert_null(FusionLibrary.resolve(_essences(["kinetic"])), "a single essence never ignites")


func test_ties_go_to_the_recipe_that_uses_the_held_gun() -> void:
	assert_eq(FusionLibrary.resolve(_essences(["beam", "kinetic", "blast"])).id, &"solar_flare",
		"a laser in hand names SOLAR FLARE, not BOOMSTICK")
	assert_eq(FusionLibrary.resolve(_essences(["kinetic", "beam", "blast"])).id, &"boomstick")


func test_classic_bar_path_reaches_a_named_fusion() -> void:
	var core := FusionCore.new()
	core.observe(&"shot", &"missile", 2)
	core.observe(&"double", &"missile", 2)
	core.observe(&"laser", &"missile", 2)
	assert_eq(core.recipe.id, &"pew_pew_protocol", "Shot, Double, Laser and Missile fuse into the classic")
	assert_true(core.recipe.overload)


func test_slots_rule_caps_the_core() -> void:
	var core := FusionCore.new()
	core.observe(&"shot", &"", 0)
	core.observe(&"double", &"", 0)
	assert_eq(core.absorbed.size(), 0, "no slots, no fusion")
	core.observe(&"laser", &"", 3)
	assert_eq(core.absorbed.size(), 1)


# --- Payloads --------------------------------------------------------------------

func test_split_sprays_shrapnel_into_enemies_behind_the_target() -> void:
	var a := _enemy(Vector2(500, 300), 1)
	_enemy(Vector2(600, 300), 2)
	var p := FusionPayloads.new()
	p.configure(_essences(["kinetic", "split"]), 1.0, 0, 1.0)
	p.report(_hitbox(a), Vector2(500, 300), 4.0, &"kinetic")
	p.flush(world)
	assert_gt(float(damage.get(2, 0.0)), 0.0, "a shard pierced into the second enemy")
	assert_eq(float(damage.get(1, 0.0)), 0.0, "shards skip the enemy that was struck")


func test_blast_splashes_the_target_and_its_neighbours() -> void:
	var a := _enemy(Vector2(500, 300), 1)
	_enemy(Vector2(530, 320), 2)
	_enemy(Vector2(900, 300), 3)
	var p := FusionPayloads.new()
	p.configure(_essences(["kinetic", "blast"]), 1.0, 0, 1.0)
	p.report(_hitbox(a), Vector2(500, 300), 4.0, &"kinetic")
	p.flush(world)
	assert_gt(float(damage.get(1, 0.0)), 0.0)
	assert_gt(float(damage.get(2, 0.0)), 0.0)
	assert_eq(float(damage.get(3, 0.0)), 0.0, "far enemies are out of the blast")


func test_payloads_never_reapply_the_source_essence() -> void:
	var a := _enemy(Vector2(500, 300), 1)
	_enemy(Vector2(530, 300), 2)
	var p := FusionPayloads.new()
	p.configure(_essences(["blast"]), 1.0, 0, 1.0)
	p.report(_hitbox(a), Vector2(500, 300), 4.0, &"blast")
	p.flush(world)
	assert_eq(p.procs, 0, "a missile's own blast does not blast again")


func test_proc_gap_limits_repeat_procs_on_one_enemy() -> void:
	var a := _enemy(Vector2(500, 300), 1)
	var p := FusionPayloads.new()
	p.configure(_essences(["kinetic", "blast"]), 1.0, 0, 1.0)
	for i in 3:
		p.report(_hitbox(a), Vector2(500, 300), 4.0, &"kinetic")
	world.tick = 100
	p.flush(world)
	assert_eq(p.procs, 1, "three hits in one tick proc once")
	world.tick = 100 + FusionPayloads.PROC_GAP_TICKS
	p.report(_hitbox(a), Vector2(500, 300), 4.0, &"kinetic")
	p.flush(world)
	assert_eq(p.procs, 2, "the gap has passed")


func test_recursion_turns_payloads_into_chain_reactions() -> void:
	var counts := []
	for recursion in [0, 2]:
		damage = {}
		for e in world.enemies:
			e.free()
		world.enemies.clear()
		var first := _enemy(Vector2(400, 300), 1)
		for i in 6:
			_enemy(Vector2(440 + i * 45, 300 + (i % 2) * 30), 2 + i)
		var p := FusionPayloads.new()
		p.configure(_essences(["kinetic", "blast", "arc"]), 1.0, recursion, 1.0)
		p.report(_hitbox(first), Vector2(400, 300), 4.0, &"kinetic")
		world.tick = 50
		p.flush(world)
		counts.append(p.hits)
	assert_gt(int(counts[1]), int(counts[0]), "recursion chains payload hits into more payloads")


func test_flush_budget_bounds_the_worst_cascade() -> void:
	var first := _enemy(Vector2(400, 300), 1)
	for i in 12:
		_enemy(Vector2(420 + (i % 4) * 30, 260 + floorf(i / 4.0) * 40), 2 + i)
	var p := FusionPayloads.new()
	p.configure(_essences(["kinetic", "blast", "arc", "split", "wave"]), 3.0, 6, 0.1)
	p.report(_hitbox(first), Vector2(400, 300), 10.0, &"kinetic")
	world.tick = 10
	p.flush(world)
	assert_lte(p.procs, FusionPayloads.MAX_PROCS_PER_FLUSH)


# --- Through the weapon system -------------------------------------------------

func test_laser_with_fused_double_reaches_past_the_first_enemy() -> void:
	var weapons := WeaponSystem.new()
	root.add_child(weapons)
	weapons.setup(root)
	var rules := RuleSet.new()
	world.rules = rules
	var bar := PowerBar.new(LAYOUT, rules)
	var origins: Array[Vector2] = [Vector2(200, 300)]
	bar.levels[&"double"] = 1
	weapons.update(1.0 / 60.0, world, false, origins, bar)
	bar.levels[&"double"] = 0
	bar.levels[&"laser"] = 1
	_enemy(Vector2(500, 300), 1)
	_enemy(Vector2(600, 300), 2)
	for i in 90:
		world.tick += 1
		weapons.update(1.0 / 60.0, world, true, origins, bar)
	weapons.stop_beams()
	assert_eq(weapons.fusion.absorbed, [&"double"] as Array[StringName])
	assert_gt(weapons.payloads.procs, 0)
	assert_gt(float(damage.get(2, 0.0)), 0.0, "the beam stops at enemy 1, but its shrapnel does not")


func test_core_changes_are_announced() -> void:
	var weapons := WeaponSystem.new()
	root.add_child(weapons)
	weapons.setup(root)
	world.rules = RuleSet.new()
	var bar := PowerBar.new(LAYOUT, world.rules)
	var origins: Array[Vector2] = [Vector2(200, 300)]
	watch_signals(EventBus)
	weapons.update(1.0 / 60.0, world, false, origins, bar)
	bar.levels[&"missile"] = 1
	weapons.update(1.0 / 60.0, world, false, origins, bar)
	assert_signal_emitted(EventBus, "fusion_changed")
	assert_signal_emitted_with_parameters(EventBus, "fusion_ignited", [&"boomstick", world.player_pos])


func test_losing_power_empties_the_core() -> void:
	var weapons := WeaponSystem.new()
	root.add_child(weapons)
	weapons.setup(root)
	weapons.fusion.observe(&"shot", &"missile", 2)
	weapons.fusion.observe(&"double", &"missile", 2)
	weapons.on_power_lost(RuleSet.new())
	assert_eq(weapons.fusion.absorbed.size(), 0)
	assert_null(weapons.fusion.recipe)
	var keep := UpgradeDef.new()
	keep.effects = {"keep_power_on_death": true}
	var rules := RuleSet.from_upgrades([keep])
	weapons.fusion.observe(&"shot", &"", 2)
	weapons.fusion.observe(&"laser", &"", 2)
	weapons.on_power_lost(rules)
	assert_eq(weapons.fusion.absorbed.size(), 1, "keep_power_on_death keeps the core too")
