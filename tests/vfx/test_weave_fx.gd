extends GutTest
## Compare actual vertices, colours and shader parameters, never id hashes.

var batch: WeaveBatch
var seen: Dictionary


func before_each() -> void:
	batch = autofree(WeaveBatch.new())
	seen = {}


func _distinct(label: String) -> void:
	assert_gt(batch.count, 0, label)
	assert_eq(batch.dropped, 0, label)
	var signature := hash(batch.buffer.slice(0, batch.count * WeaveBatch.STRIDE))
	assert_false(seen.has(signature), "%s duplicates %s" % [label, seen.get(signature, "")])
	seen[signature] = label


func test_each_layer_changes_the_rendered_shot_or_impact() -> void:
	var bursts := WeaveBursts.new()
	for id: StringName in LayerLibrary.layer_ids():
		batch.begin(0.27, false, true)
		var look := WeaveLook.resolve(&"shot", PackedStringArray([id]))
		assert_true(look.valid, id)
		if LayerLibrary.layer(id).kind == LayerDef.Kind.TRIGGER:
			bursts.reset()
			bursts.emit(&"trigger", look, Vector2(120, 40), id)
			bursts.advance(0.2)
			bursts.draw(batch)
		else:
			WeaveStrokes.dart(batch, look, Vector2.ZERO, 0.0)
		_distinct(id)
	assert_gte(seen.size(), 30)


func test_guns_and_variants_have_distinct_muzzles_rounds_and_hits() -> void:
	var bursts := WeaveBursts.new()
	for kind: StringName in [&"muzzle", &"dart", &"spark"]:
		for id: StringName in WeaponLibrary.ids():
			var look := WeaveLook.resolve(id, PackedStringArray())
			assert_true(look.valid, id)
			batch.begin(0.27, false, true)
			if kind == &"dart":
				WeaveStrokes.dart(batch, look, Vector2.ZERO, 0.0, 1, false)
			else:
				bursts.reset()
				bursts.emit(kind, look, Vector2.ZERO)
				bursts.advance(0.05)
				bursts.draw(batch)
			_distinct("%s/%s" % [kind, id])


func _sigil(kind: StringName, id: StringName) -> void:
	assert_true(WeaveSigils.has_signature(kind, id), id)
	batch.begin(0.27, false, true)
	# Force identical inks: geometry itself must distinguish the builds.
	WeaveSigils.draw(batch, kind, id, Vector2.ZERO, 36, 0.41, Color.CYAN, Color.GREEN)
	assert_lte(batch.count, WeaveBursts.SIGIL_BUDGET, id)
	_distinct("%s/%s" % [kind, id])


func test_all_reactions_combos_and_recipes_have_unique_geometry() -> void:
	for reaction in LayerLibrary.reactions():
		var look := WeaveLook.resolve(&"shot", PackedStringArray([reaction.a, reaction.b]))
		assert_true(look.valid)
		assert_ne(look.head, look.tail)
		_sigil(&"reaction", reaction.id)
	for combo in LayerLibrary.combos():
		var look := WeaveLook.resolve(&"shot", combo.requires)
		assert_true(look.valid)
		assert_eq(look.combo, combo.id)
		_sigil(&"combo", combo.id)
	for recipe in FusionLibrary.recipes():
		var look := WeaveLook.resolve(&"shot", PackedStringArray(), recipe.id)
		assert_true(look.valid)
		assert_eq(look.recipe, recipe.id)
		_sigil(&"recipe", recipe.id)
	assert_gte(seen.size(), 59)


func test_fusion_is_order_independent_and_changes_the_link_geometry() -> void:
	var toxic := WeaveLook.resolve(&"shot", PackedStringArray(["poison", "burn"]))
	var reverse := WeaveLook.resolve(&"shot", PackedStringArray(["burn", "poison"]))
	assert_eq(toxic.elements, WeaveLook.BURN | WeaveLook.POISON)
	assert_eq(toxic.head, reverse.head)
	assert_eq(toxic.tail, reverse.tail)
	assert_gt(toxic.head.r, toxic.head.g)
	assert_gt(toxic.tail.g, toxic.tail.r)
	for id: String in ["shock", "freeze"]:
		var look := WeaveLook.resolve(&"shot", PackedStringArray(["chain", id]))
		look.head = Color.WHITE
		look.tail = Color.WHITE
		batch.begin(0.2, false, true)
		WeaveStrokes.link(batch, look, Vector2.ZERO, Vector2(140, 0), 1.0)
		_distinct(id)


func test_level_tints_keep_neon_fire_and_respect_the_blood_role() -> void:
	var original := VfxBus.tint
	var gore := Settings.instance().gore_intensity
	var access := AccessibilityOptions.live
	AccessibilityOptions.live = null
	Settings.instance().gore_intensity = 3
	for level in LevelLibrary.all():
		VfxBus.tint = level.vfx_tint
		var look := WeaveLook.resolve(&"shot", PackedStringArray(["burn", "poison"]))
		assert_gt((look.head * VfxBus.tint.tint).v, 0.75, level.id)
		assert_gt((look.tail * VfxBus.tint.tint).v, 0.75, level.id)
		if level.id == &"level_1":
			assert_eq(look.head, Color("ff6016"))
			assert_eq(look.tail, Color("7fff19"))
		if level.id == &"level_3":
			var red := WeaveLook.resolve(&"shot", PackedStringArray(["bleed"]))
			assert_eq(red.head, VfxBus.tint.resolve_color(&"blood", Color.WHITE))
			Settings.instance().gore_intensity = 0
			var clean := WeaveLook.resolve(&"shot", PackedStringArray(["bleed"]))
			assert_ne(clean.head, red.head)
	VfxBus.tint = original
	Settings.instance().gore_intensity = gore
	AccessibilityOptions.live = access


func test_event_binding_accessibility_and_reset() -> void:
	var fx := VFX.weave
	var old := AccessibilityOptions.live
	var level := fx.preference.level
	var reduced := Settings.instance().reduced_motion_enabled
	fx.reset()
	fx.preference.level = 2
	Settings.instance().reduced_motion_enabled = false
	AccessibilityOptions.live = AccessibilityOptions.new()
	AccessibilityOptions.live.flash_reduction = true
	AccessibilityOptions.live.high_contrast_bullets = true
	EventBus.weave_changed.emit("", LayerLibrary.combo(&"combustor").requires, &"combustor")
	EventBus.fusion_changed.emit(PackedStringArray(), PackedStringArray(), &"bone_saw")
	EventBus.player_fired.emit(&"shot", Vector2(250, 300))
	EventBus.player_fired.emit(&"missile", Vector2(250, 300))
	assert_eq(fx.main.gun, &"shot")
	assert_eq(fx.main.combo, &"combustor")
	assert_eq(fx.main.recipe, &"bone_saw")
	assert_true(fx.bursts.low_detail())
	assert_eq(fx.bursts.live, 2, "no muzzle flash")
	assert_eq(fx.bursts.particles, 0)
	fx._process(0.01)
	assert_eq(fx.batch.clock, 0.0)
	assert_eq(fx.batch.self_modulate.a, 1.0)
	assert_gt(fx.batch.count, 0)
	assert_lt(fx.z_index, 40)
	AccessibilityOptions.live.flash_reduction = false
	Settings.instance().reduced_motion_enabled = true
	fx._process(0.01)
	assert_true(fx.batch.quiet)
	fx.preference.level = 0
	fx._process(0.01)
	assert_eq(fx.batch.count, 0)
	fx.reset()
	assert_eq(fx.bursts.live, 0)
	assert_null(fx.main)
	fx.preference.level = level
	AccessibilityOptions.live = old
	Settings.instance().reduced_motion_enabled = reduced


func test_retired_contacts_and_confirmed_reactions_play_once() -> void:
	var sim := LayerSim.new()
	var view := WeavePlayback.new()
	var bursts := WeaveBursts.new()
	var look := WeaveLook.resolve(&"shot", PackedStringArray(["shock", "freeze", "mark"]))
	for i in 2:
		var shot := sim._pool[i]
		shot.pos = Vector2(200 + i * 64, 300)
		shot.hit[i] = true
		shot.triggers.append(&"mark")
		sim.reaction_ids.append(&"shatter")
	view.sample(sim, batch, bursts, look)
	assert_eq(bursts.live, 4)
	assert_eq(bursts.pool[2].id, &"shatter")
	assert_eq(bursts.pool[2].at, Vector2(200, 300))
	assert_eq(bursts.pool[3].at, Vector2(264, 300))
	view.sample(sim, batch, bursts, look)
	assert_eq(bursts.live, 4)
	sim.fx.sim = null


func test_live_volley_tracks_sim_positions_and_does_not_draw_enemy_bullets() -> void:
	var stack := LayerStack.new()
	stack.merge_weapon(&"shot")
	var sim := LayerSim.new()
	var view := WeavePlayback.new()
	var bursts := WeaveBursts.new()
	var look := WeaveLook.resolve(&"shot", PackedStringArray(stack.order))
	var origin := Vector2(120, 350)
	var world := WorldContext.new()
	var count := sim.on_shot(origin, stack, 10, 1.0)
	assert_gt(count, 0)
	sim.tick(1.0 / 60.0, world, 1.0)
	view.sample(sim, batch, bursts, look)
	var first := sim._pool[0]
	var center := Vector2(batch.buffer[3], batch.buffer[7])
	assert_almost_eq(center, first.pos - first.vel.normalized() * look.length * 0.33, Vector2.ONE * 0.01)
	var before := hash(batch.buffer)
	batch.begin(0.0, false, true)
	world.bullets = autofree(BulletField.new())
	world.bullets.setup(CombatSpace.new())
	var bullet := WeaponLibrary.get_weapon(&"shot").pattern.bullet
	world.bullets.spawn(bullet, origin, Vector2.LEFT, BulletField.Team.ENEMY)
	view.sample(sim, batch, bursts, look)
	view.base_shots(batch, world.bullets, {bullet: look})
	assert_eq(hash(batch.buffer), before)
	world.bullets.spawn(bullet, origin, Vector2.RIGHT, BulletField.Team.PLAYER)
	view.base_shots(batch, world.bullets, {bullet: look})
	assert_ne(hash(batch.buffer), before)
	world.bullets.dispose()
	world.bullets.combat.dispose()
	sim.fx.sim = null


func test_shared_bullet_def_keeps_launch_ink_and_missile_does_not_steal_volley() -> void:
	var view := WeavePlayback.new()
	var shot := WeaveLook.resolve(&"shot", PackedStringArray())
	var double := WeaveLook.resolve(&"double", PackedStringArray())
	var missile := WeaveLook.resolve(&"missile", PackedStringArray())
	view.remember(32, shot, true)
	view.remember(32, missile, false)
	view.remember(47, double, true)
	assert_same(view.at_birth(32, true), shot)
	assert_same(view.at_birth(32, false), shot)
	assert_same(view.at_birth(47, false), double)
	view.remember(32 + WeavePlayback.HISTORY, missile, false)
	assert_null(view.at_birth(32, true))
	assert_same(view.at_birth(32 + WeavePlayback.HISTORY, true), missile)


func test_fuzz_random_stacks_and_heavy_fire_stay_in_fixed_pools() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 526
	var layers := LayerLibrary.layer_ids()
	var guns := WeaponLibrary.ids()
	var bursts := WeaveBursts.new()
	var peak := 0
	var bounded := true
	for frame in 360:
		var stack := LayerStack.new()
		for i in 16:
			stack.add_layer(layers[rng.randi_range(0, layers.size() - 1)])
		var gun: StringName = guns[rng.randi_range(0, guns.size() - 1)]
		var look := WeaveLook.resolve(gun, PackedStringArray(stack.order))
		batch.begin(frame / 60.0, false, not bursts.low_detail())
		for i in LayerBalance.MAX_PROJECTILES:
			WeaveStrokes.dart(batch, look, Vector2(i * 10, 20), i * 0.2)
		for reaction in stack.reactions():
			bursts.emit(&"reaction", look, Vector2.ZERO, reaction.id)
		for trigger in look.impacts:
			bursts.emit(&"trigger", look, Vector2.ZERO, trigger)
		bursts.draw(batch)
		peak = maxi(peak, bursts.live)
		bounded = bounded and bursts.drawn_signatures == bursts.signatures
		var active := 0
		for i in bursts.live:
			active += bursts.pool[i].particles
		bounded = bounded and look.valid and active == bursts.particles and active <= WeaveBursts.MAX_PARTICLES
		bounded = bounded and bursts.live <= WeaveBursts.MAX_EMITTERS and batch.count <= WeaveBatch.CAP and batch.dropped == 0
		bursts.advance(1.0 / 60.0)
	assert_true(bounded)
	assert_eq(peak, WeaveBursts.MAX_EMITTERS)
	assert_eq(bursts.pool.size(), WeaveBursts.MAX_EMITTERS)
	bursts.advance(1.0)
	assert_eq(bursts.live, 0)
	assert_eq(bursts.particles, 0)


func test_full_shot_budget_leaves_space_for_every_signature() -> void:
	var bursts := WeaveBursts.new()
	var look := WeaveLook.resolve(&"shot", PackedStringArray(["burn", "poison"]))
	var reactions := LayerLibrary.reactions()
	for i in WeaveBursts.MAX_EMITTERS:
		bursts.emit(&"reaction", look, Vector2(i, 12), reactions[i % reactions.size()].id)
	batch.begin(0.12, false, false)
	batch.count = WeaveBatch.SHOT_BUDGET
	bursts.draw(batch)
	assert_eq(bursts.drawn_signatures, WeaveBursts.MAX_EMITTERS)
	assert_eq(batch.dropped, 0)


func test_split_inherits_the_launch_profile_after_a_weapon_swap() -> void:
	var view := WeavePlayback.new()
	var sim := LayerSim.new()
	var missile := WeaveLook.resolve(&"missile", PackedStringArray(["split"]))
	var main := WeaveLook.resolve(&"double", PackedStringArray(["split"]))
	view.remember(30, missile, false)
	view._tick = 36
	var parent := sim._pool[3]
	parent.age = 0.1
	parent.pos = Vector2(200, 120)
	parent.hit[3] = true
	var child := sim._pool[0]
	child.alive = true
	child.origin = parent.pos
	child.depth = 1
	view.sample(sim, batch, WeaveBursts.new(), main)
	assert_same(view._looks[0], missile)
	sim.fx.sim = null
