extends GutTest

class Pilot:
	extends RefCounted
	var auto_fire := true
	func read(_ctx: WorldContext, _buy: bool) -> PlayerIntent:
		return PlayerIntent.new()


class Flight:
	extends CampaignFlight
	var damage: Dictionary = {}
	var remaining: Dictionary = {}
	var contacts: Array[Dictionary] = []
	func _init() -> void:
		super(&"level_1", 7)
	func damage_target(mode: RearViewMode, id: int, amount: float) -> bool:
		if mode.rail_space.find_id(id) < 0:
			return false
		if mode.entity_kinds.get(id) == &"guardian" and sprites.get(id) != "miniboss_weakpoint":
			return false
		damage[id] = float(damage.get(id, 0.0)) + amount
		contacts.append({"id": id, "damage": amount})
		if remaining.has(id):
			remaining[id] = float(remaining[id]) - amount
			if float(remaining[id]) <= 0.0:
				mode.rail_space.despawn(id)
				mode.entity_kinds.erase(id)
		return true


var world: GameWorld
var mode: RearViewMode
var flight: Flight
var runtime: RailWeapons
var rules: RuleSet
var old_scale: float
var sound_requests: Array[Dictionary] = []


func before_each() -> void:
	old_scale = LayerBalance.forced_scale
	LayerBalance.forced_scale = 0.0
	rules = RuleSet.new()
	world = GameWorld.new()
	add_child_autofree(world)
	world.setup_run(preload("res://data/power_bar/classic.tres"), rules, 3, Pilot.new())
	world.ctx.rules = rules
	world.set_physics_process(false)
	mode = RearViewMode.new()
	add_child_autofree(mode)
	flight = Flight.new()
	mode.flight = flight
	mode.transition.phase = RearTransition.Phase.ACTIVE
	mode._health_current = 5.0
	mode._health_state = {"current": 5.0}
	runtime = RailWeapons.new()
	runtime.bind(world, mode)
	sound_requests.clear()
	EventBus.sound_requested.connect(_record_sound)


func after_each() -> void:
	EventBus.sound_requested.disconnect(_record_sound)
	runtime.close()
	LayerBalance.forced_scale = old_scale


func _record_sound(hook: String, pitch: float) -> void:
	sound_requests.append({"hook": hook, "pitch": pitch, "time": runtime.clock})


func equip(id: String) -> void:
	rules.values["shot_weapon"] = id
	world.controller.weapons.fusion.clear()
	runtime.bind(world, mode)


func target(id: int, at: Vector3, kind: StringName = &"drone", radius: float = 0.4) -> void:
	mode.rail_space.spawn(id, at, Vector3.ZERO, radius)
	mode.entity_kinds[id] = kind
	flight.sprites[id] = "miniboss_idle" if kind == &"guardian" else "drone_a"


func run_ticks(count: int, fire: bool = true, charge: bool = false) -> void:
	var intent := PlayerIntent.make(Vector2.ZERO, fire, false)
	intent.charge = charge
	for _i in count:
		runtime.step(intent, GameWorld.DT)


func test_projectiles_travel_and_use_live_damage_rules_without_advancing_side_state() -> void:
	target(1, Vector3(0, 0, 8))
	rules.values["damage_mult"] = 2.5
	world.controller.weapons._cooldowns[&"shot"] = 0.37
	var time := world.ctx.time
	var fusion_before := world.controller.weapons.fusion.essences()
	run_ticks(1)
	assert_false(flight.damage.has(1), "No hitscan fallback on projectile fire")
	assert_eq(runtime.bullets.live.size(), 1)
	assert_eq(runtime.bullets.live[0].asset_key, runtime.main.pattern.bullet.sprite_key)
	assert_almost_eq(runtime.bullets.live[0].velocity.length(),
		runtime.main.pattern.speed * runtime.UNITS, 0.001)
	run_ticks(30, false)
	assert_almost_eq(float(flight.damage.get(1, 0.0)), runtime.main.pattern.bullet.damage * 2.5, 0.001)
	assert_eq(world.ctx.time, time)
	assert_eq(world.controller.weapons._cooldowns[&"shot"], 0.37)
	assert_eq(world.controller.weapons.fusion.essences(), fusion_before)
	assert_eq(world.bullets.count(BulletField.Team.PLAYER), 0)


func test_live_rate_main_missile_and_option_loadout() -> void:
	run_ticks(60)
	var baseline := runtime.shots_fired
	runtime.bind(world, mode)
	rules.values["fire_rate_mult"] = 2.0
	run_ticks(60)
	assert_gt(runtime.shots_fired, baseline)
	rules.values["double_weapon"] = "scatter"
	rules.values["missile_weapon"] = "missile_two_way"
	world.controller.receiver.bar.levels[&"double"] = 1
	world.controller.receiver.bar.levels[&"option"] = 2
	world.controller.receiver.bar.levels[&"missile"] = 1
	rules.values["option_formation"] = "fixed"
	runtime.bind(world, mode)
	run_ticks(1)
	assert_eq(runtime.main.id, &"scatter")
	assert_eq(runtime.missile.id, &"missile_two_way")
	assert_eq(runtime.options.live.size(), 2)
	assert_eq(runtime.bullets.live.size(), runtime.main.pattern.count * 3)
	assert_eq(runtime.missiles.live.size(), 2)
	assert_ne(runtime.origins[1], runtime.origins[2])


func test_beam_stops_on_first_hull_and_release_removes_it() -> void:
	equip("laser")
	target(1, Vector3(0, 0, 8))
	target(2, Vector3(0, 0, 12))
	run_ticks(1)
	assert_almost_eq(float(flight.damage.get(1, 0.0)), runtime.main.damage * GameWorld.DT, 0.001)
	assert_false(flight.damage.has(2))
	var beam: Dictionary = {}
	for p in runtime.effects.live:
		if p.kind == &"beam":
			beam = p
	assert_false(beam.is_empty())
	assert_true(bool(beam.get("continuous", false)))
	assert_lt(float(beam.get("to", Vector3(0, 0, 100)).z), 8.0)
	run_ticks(1, false)
	for p in runtime.primitives:
		assert_false(bool(p.continuous))


func test_rail_pierces_in_range_targets_but_not_guardian_armor() -> void:
	equip("rail")
	target(1, Vector3(0, 0, 8))
	target(2, Vector3(0, 0, 12), &"guardian")
	target(3, Vector3(0, 0, 20))
	target(4, Vector3(0, 0, 60))
	run_ticks(1)
	assert_almost_eq(float(flight.damage.get(1, 0.0)), runtime.main.damage, 0.001)
	assert_false(flight.damage.has(2))
	assert_almost_eq(float(flight.damage.get(3, 0.0)), runtime.main.damage, 0.001)
	assert_false(flight.damage.has(4))
	flight.sprites[2] = "miniboss_weakpoint"
	run_ticks(34)
	assert_gt(float(flight.damage.get(2, 0.0)), 0.0)


func test_chain_hops_without_repeating_targets() -> void:
	equip("arc")
	target(1, Vector3(1, 0, 7))
	target(2, Vector3(-1, 1, 10))
	target(3, Vector3(2, -1, 12))
	run_ticks(1)
	assert_eq(flight.damage.size(), 3)
	for id in flight.damage:
		assert_almost_eq(float(flight.damage[id]), runtime.main.damage, 0.001)
	var arcs := 0
	for p in runtime.effects.live:
		if p.kind == &"arc":
			arcs += 1
			assert_eq(p.points.size(), 4)
	assert_eq(arcs, 1)


func test_missiles_home_and_splash_and_ripples_hit_each_target_once() -> void:
	equip("missile")
	target(1, Vector3(1.0, 0.4, 9))
	target(2, Vector3(1.2, 0.4, 9.2))
	run_ticks(1)
	var first_velocity: Vector3 = runtime.missiles.live[0].velocity
	run_ticks(6, false)
	assert_ne(runtime.missiles.live[0].velocity, first_velocity)
	run_ticks(100, false)
	assert_gt(float(flight.damage.get(1, 0.0)), 0.0)
	assert_gt(float(flight.damage.get(2, 0.0)), 0.0)
	flight.damage.clear()
	equip("ripple")
	run_ticks(1)
	run_ticks(90, false)
	assert_almost_eq(float(flight.damage.get(1, 0.0)), runtime.main.damage, 0.001)
	assert_almost_eq(float(flight.damage.get(2, 0.0)), runtime.main.damage, 0.001)


func test_swept_contacts_catch_crossing_targets_between_weapon_ticks() -> void:
	target(1, Vector3(-3, 0, 6))
	runtime.space.refresh()
	runtime.space.remember()
	mode.rail_space.positions[0] = Vector3(3, 0, 6)
	var fraction := runtime.space.crossing(1, Vector3(0, 0, 5), Vector3(0, 0, 7), 0.1, true)
	assert_lt(fraction, 1.0)
	assert_gt(fraction, 0.0)
	assert_eq(runtime.space.crossing(1, Vector3(0, 0, 5), Vector3(0, 0, 7), 0.1), INF)


func test_charge_releases_actual_pattern_and_close_cancels_every_primitive() -> void:
	runtime.charge_wiring.set_weapon_stages(&"shot", ChargeStageDef.new())
	run_ticks(20, false, true)
	assert_eq(runtime.bullets.live.size(), 0)
	assert_eq(runtime.charges.live.size(), 1)
	run_ticks(1, false)
	assert_eq(runtime.charges.live.size(), 0)
	assert_eq(runtime.bullets.live.size(), 1)
	assert_gt(float(runtime.bullets.live[0].damage), runtime.main.pattern.bullet.damage)
	run_ticks(20, false, true)
	runtime.close()
	assert_eq(runtime.primitives.size(), 0)
	assert_false(runtime.charge_wiring.model.is_charging())
	runtime.close()
	assert_eq(runtime.missiles.live.size(), 0)


func test_fusion_uses_recipe_potency_and_on_hit_payloads() -> void:
	equip("rail")
	world.controller.weapons.fusion.adopt([&"missile"], [&"arc"])
	target(1, Vector3(0, 0, 8))
	target(2, Vector3(1, 0, 8))
	run_ticks(1)
	assert_not_null(runtime.fusion.recipe)
	assert_eq(runtime.fusion.recipe.id, &"omega_shotty")
	assert_gt(runtime.payloads.procs, 0)
	assert_gt(float(flight.damage.get(2, 0.0)), 0.0,
		"Off-axis target takes composed blast/arc payloads")
	assert_lte(runtime.payloads.procs, FusionPayloads.MAX_PROCS_PER_FLUSH)
	assert_eq(world.controller.weapons.payloads.procs, 0)


func test_current_named_weaves_arm_shared_plans_and_keep_damage_bounded() -> void:
	LayerBalance.forced_scale = 1.0
	for combo in LayerLibrary.combos():
		runtime.bind(world, mode)
		runtime._composition._locked = true
		runtime._composition._demo = combo.requires
		runtime._revision = -1
		flight.damage.clear()
		mode.rail_space.clear()
		mode.entity_kinds.clear()
		for i in 12:
			target(i + 1, Vector3((i % 3 - 1) * 1.1, 0, 6 + floorf(i / 3.0) * 1.4), &"drone", 0.6)
		run_ticks(1)
		var plan := WeaveVolley.plan(runtime.weave)
		assert_eq(runtime.woven.live.size(), int(plan.count), String(combo.id))
		var expected := WeaveLook.resolve(runtime.main.id, PackedStringArray(runtime.weave.ids()))
		assert_eq(runtime.woven.live[0].color, expected.head)
		_assert_look(runtime.woven.live[0], expected)
		run_ticks(120)
		assert_gt(runtime.layers.procs, 0, String(combo.id) + " has native rail impact behavior")
		assert_lte(runtime.woven.live.size(), LayerBalance.MAX_PROJECTILES)
		assert_lte(runtime.effects.live.size(), RailWeapons.EFFECT_CAP)
		assert_lte(runtime.primitives.size(), 513)
		assert_gte(runtime.layers.budget, 0)


func test_swap_uses_existing_event_only_while_active_and_preserves_side_clock() -> void:
	runtime.close()
	var scene := preload("res://src/core/main.tscn").instantiate()
	add_child_autofree(scene)
	var controller := scene.get_node("RunController") as RunController
	controller.profile.read_only = true
	controller.autoplay = true
	controller.tutorial_pending = false
	controller.start_run(7)
	world = controller.world
	world.set_physics_process(false)
	world.controller.receiver.bar.levels[&"double"] = 0
	world.controller.receiver.bar.levels[&"laser"] = 0
	world.controller.receiver.bar.levels[&"missile"] = 0
	var upgrade := UpgradeDef.new()
	upgrade.id = &"rail_test"
	upgrade.effects = {"shot_weapon": "rail"}
	controller.run.rack.install(1, upgrade)
	world.weapon_rack.cooldown = 0.0
	var time := world.ctx.time
	runtime.bind(world, mode)
	var intent := PlayerIntent.new()
	intent.swap = true
	mode.transition.phase = RearTransition.Phase.ENTER
	runtime.step(intent, GameWorld.DT)
	assert_eq(world.weapon_rack.active, 0)
	mode.transition.phase = RearTransition.Phase.ACTIVE
	runtime.step(intent, GameWorld.DT)
	assert_eq(world.weapon_rack.active, 1)
	assert_eq(runtime.main.id, &"rail")
	runtime.step(intent, GameWorld.DT)
	assert_eq(world.weapon_rack.active, 1, "Native rack cooldown refuses repeated swaps")
	run_ticks(28, false)
	runtime.step(intent, GameWorld.DT)
	assert_eq(world.weapon_rack.active, 0)
	assert_ne(runtime.main.id, &"rail")
	assert_eq(world.ctx.time, time)
	runtime.close()
	controller.return_to_title()


func test_laser_uses_authored_sound_at_bounded_cadence_and_stops_on_release() -> void:
	equip("laser")
	assert_eq(runtime.main.sound, "")
	assert_eq(runtime.style.sound_for(runtime.main.beam_vfx).hook, "laser")
	world.controller.receiver.bar.levels[&"option"] = 3
	run_ticks(60)
	assert_gt(sound_requests.size(), 1, "Held beam repeats its authored cue")
	assert_lte(sound_requests.size(), 9, "Options do not multiply beam sound requests")
	var previous := -INF
	for request in sound_requests:
		assert_eq(request.hook, "laser")
		assert_eq(request.pitch, 1.0)
		assert_gte(float(request.time) - previous + 0.000001, RailWeaponStyle.BEAM_SOUND_GAP)
		assert_gte(float(request.time) - previous + 0.000001, SfxMix.min_gap("laser"))
		previous = float(request.time)
	var held_count := sound_requests.size()
	run_ticks(60, false)
	assert_eq(sound_requests.size(), held_count, "Released beam never schedules another cue")
	runtime.close()
	run_ticks(60)
	assert_eq(sound_requests.size(), held_count, "Closed runtime cannot repeat audio")
	runtime.bind(world, mode)
	run_ticks(1)
	assert_eq(sound_requests.size(), held_count + 1, "Rebind resets the local audio clock")


func test_rail_uses_authored_fire_sound_once_per_volley_and_explicit_sound_takes_priority() -> void:
	equip("rail")
	assert_eq(runtime.main.sound, "")
	assert_eq(runtime.style.sound_for(runtime.main.beam_vfx).hook, "rail")
	world.controller.receiver.bar.levels[&"option"] = 3
	run_ticks(1)
	assert_eq(sound_requests.size(), 1)
	assert_eq(sound_requests[0].hook, "rail")
	assert_eq(sound_requests[0].pitch, 1.0)
	run_ticks(60, false)
	assert_eq(sound_requests.size(), 1, "The rail afterimage cannot repeat its sound")
	var explicit := runtime.main.duplicate() as WeaponDef
	explicit.sound = "shot"
	RailWeaponFire.fire(runtime, explicit)
	assert_eq(sound_requests.size(), 2, "Explicit firing sound suppresses the VFX fallback")
	assert_eq(sound_requests[1].hook, "shot")


func test_missile_plays_authored_impact_pitch_only_after_contact() -> void:
	equip("missile")
	target(1, Vector3(1.0, 0.4, 9))
	run_ticks(1)
	assert_eq(sound_requests.size(), 1)
	assert_eq(sound_requests[0].hook, "missile", "Launch must not play the explosion early")
	run_ticks(100, false)
	var impacts := 0
	for request in sound_requests:
		if request.hook == "explode_small":
			impacts += 1
			assert_eq(request.pitch, 1.25, "Pitch comes from explode_missile's sound block")
			assert_gt(float(request.time), GameWorld.DT)
	assert_eq(impacts, 1)


func _assert_look(p: Dictionary, expected: WeaveLook) -> void:
	var look: Dictionary = p.get("look", {})
	assert_false(look.is_empty(), "Resolved look reaches the pooled primitive")
	for key in ["gun", "teeth", "fan", "length", "shapes", "motions", "impacts", "elements",
			"head", "tail", "spark", "combo", "recipe", "valid"]:
		assert_eq(look.get(key), expected.get(key), key)


func _effect(id: StringName) -> Dictionary:
	for p in runtime.effects.live:
		if p.vfx_id == id:
			return p
	return {}


func _stack(ids: Array) -> LayerStack:
	var stack := LayerStack.new()
	for id: StringName in ids:
		stack.add_layer(id)
	return stack


func test_named_weaves_preserve_resolved_element_colors_and_signatures() -> void:
	LayerBalance.forced_scale = 1.0
	var builds: Array[PackedStringArray] = [LayerLibrary.combo(&"sun_lance").requires,
		LayerLibrary.combo(&"glacier_needle").requires, PackedStringArray(["mine", "fork"]),
		PackedStringArray(["burn", "shock", "poison"])]
	var heads: Array[Color] = []
	for ids in builds:
		runtime.bind(world, mode)
		runtime._composition._locked = true
		runtime._composition._demo = ids
		runtime._revision = -1
		world.controller.weapons.fusion.adopt([&"missile"], [])
		run_ticks(1)
		var expected := WeaveLook.resolve(runtime.main.id, ids, runtime.fusion.recipe.id)
		_assert_look(runtime.woven.live[0], expected)
		_assert_look(runtime.bullets.live[0], expected)
		_assert_look(_effect(runtime.main.muzzle_vfx), expected)
		assert_eq(runtime.woven.live[0].look.signature, runtime.weave.signature())
		heads.append(expected.head)
		var saved: Dictionary = runtime.woven.live[0].look
		var missile := WeaponLibrary.get_weapon(&"missile")
		RailWeaponFire.launch(runtime, missile, mode.player_position,
			Vector3.BACK, Vector3.RIGHT, 0.0, missile.damage)
		_assert_look(runtime.missiles.live[0], WeaveLook.resolve(missile.id, ids, runtime.fusion.recipe.id))
		runtime.weave = _stack([&"void"])
		runtime.style.weapon_look(runtime, runtime.main.id)
		assert_eq(saved.head, expected.head, "In-flight shots keep their resolved palette")
	assert_ne(heads[0], heads[1], "Named builds keep contrasting elemental ink")
	assert_ne(heads[3], Color(1, 0.82, 0.35, 1), "Three-element mix is not the label's gold")


func test_authored_flipbooks_trails_and_source_impacts_reach_primitives() -> void:
	run_ticks(1)
	var muzzle := _effect(&"muzzle_shot")
	assert_eq(muzzle.asset_key, "muzzle_flash")
	_check_effect_blocks(muzzle.effect, &"muzzle_shot")
	RailWeaponFire.burst(runtime, Vector3(0, 0, 8), &"hit_spark", Color.WHITE)
	var spark := _effect(&"hit_spark")
	assert_eq(spark.asset_key, "impact_spark")
	_check_effect_blocks(spark.effect, &"hit_spark")
	equip("missile")
	run_ticks(1)
	_check_effect_blocks(runtime.missiles.live[0].trail, runtime.main.trail_vfx)
	assert_eq(runtime.missiles.live[0].asset_key, "bullet_missile")
	RailWeaponFire.burst(runtime, Vector3(0, 0, 8), runtime.main.impact_vfx, Color.WHITE)
	var explosion := _effect(runtime.main.impact_vfx)
	assert_eq(explosion.life, VFX.get_def(runtime.main.impact_vfx).lifetime)
	RailWeaponFire.age_effects(runtime, 0.5)
	assert_false(_effect(runtime.main.impact_vfx).is_empty(), "Authored effect outlives the old 0.45s clamp")
	for weapon in ["rail", "arc", "ripple"]:
		equip(weapon)
		mode.rail_space.clear()
		target(1, Vector3(0, 0, 8))
		run_ticks(1)
		if weapon == "ripple":
			assert_eq(runtime.ripples.live[0].impact_vfx, runtime.main.impact_vfx)
			run_ticks(20, false)
		var impact := _effect(runtime.main.impact_vfx)
		assert_false(impact.is_empty(), weapon + " uses its own impact definition")
		if not impact.is_empty():
			_check_effect_blocks(impact.effect, runtime.main.impact_vfx)
		if weapon == "arc":
			_check_effect_blocks(_effect(runtime.main.beam_vfx).effect, runtime.main.beam_vfx)
	equip("laser")
	mode.rail_space.clear()
	flight.damage.clear()
	target(1, Vector3(0, 0, 8), &"guardian")
	run_ticks(1)
	assert_false(_effect(&"armor_spark").is_empty())
	assert_true(_effect(runtime.main.impact_vfx).is_empty())
	assert_true(flight.damage.is_empty())
	assert_null(runtime.statuses.status_for(1), "Invulnerable armor cannot acquire beam burn")


func _check_effect_blocks(metadata: Dictionary, id: StringName) -> void:
	var definition := VFX.get_def(id)
	assert_eq(metadata.life, definition.lifetime)
	assert_eq(metadata.blocks.size(), definition.blocks.size())
	for i in definition.blocks.size():
		var source := definition.blocks[i]
		var block: Dictionary = metadata.blocks[i]
		assert_eq(block.block, source.block)
		assert_eq(block.params, source.params, "Preserve frame duration/size, trail ink and lightning jitter")
		assert_eq(block.delay, source.delay)
		assert_eq(block.material, source.material)


func test_lethal_weave_hit_still_chains_and_reacts() -> void:
	LayerBalance.forced_scale = 1.0
	var at := Vector3(0, 0, 8)
	target(1, at)
	target(2, at + Vector3(0.5, 0, 0))
	flight.remaining[1] = 1.0
	runtime.space.refresh()
	runtime.layers.begin_tick(runtime, GameWorld.DT)
	runtime.weave = _stack([&"burn", &"shock"])
	var p := runtime.woven.acquire(&"weave", at)
	p.stack = runtime.weave
	p.elements.append_array([&"burn", &"shock"])
	p.damage = 10.0
	runtime.layers.impact(runtime, p, 1, at)
	assert_false(runtime.space.exists(1), "Fixture removes lethal victims synchronously")
	assert_has(runtime.layers.reaction_ids, &"plasma")
	var shock := LayerLibrary.layer(&"shock")
	var plasma := LayerLibrary.reaction_for(&"burn", &"shock")
	assert_almost_eq(float(flight.damage.get(2, 0.0)),
		10.0 * (shock.damage_scale + plasma.damage_scale), 0.0001,
		"Survivor receives both the elemental chain and plasma splash")
	assert_false(runtime.layers.fx.racks.has(1), "Dead victims retain no DOT rack")
	assert_false(runtime.layers.fx.marked.has(1))


func test_lethal_weave_reaction_keeps_its_children_and_look() -> void:
	LayerBalance.forced_scale = 1.0
	var at := Vector3(0, 0, 8)
	target(1, at)
	flight.remaining[1] = 1.0
	runtime.space.refresh()
	runtime.layers.begin_tick(runtime, GameWorld.DT)
	runtime.weave = _stack([&"shock", &"freeze"])
	var p := runtime.woven.acquire(&"weave", at)
	p.stack = runtime.weave
	p.elements.append_array([&"shock", &"freeze"])
	p.damage = 10.0
	p.look = runtime.style.weapon_look(runtime, runtime.main.id)
	var expected := WeaveLook.resolve(runtime.main.id, PackedStringArray(runtime.weave.ids()))
	runtime.layers.impact(runtime, p, 1, at)
	assert_false(runtime.space.exists(1))
	assert_has(runtime.layers.reaction_ids, &"shatter")
	assert_eq(runtime.woven.live.size(), 1 + LayerLibrary.reaction_for(&"shock", &"freeze").spawn)
	for child in runtime.woven.live:
		if int(child.depth) == 0:
			continue
		assert_almost_eq(float(child.damage), 3.5, 0.0001)
		assert_gt(child.velocity.length(), 0.0)
		_assert_look(child, expected)
	assert_false(runtime.layers.fx.racks.has(1))


func test_blast_damages_struck_large_guardian() -> void:
	world.controller.weapons.fusion.adopt([&"missile"], [])
	target(1, Vector3(0, 0, 8), &"guardian", 1.25)
	flight.sprites[1] = "miniboss_weakpoint"
	run_ticks(1)
	assert_eq(runtime.fusion.recipe.id, &"boomstick")
	run_ticks(20, false)
	var bullet_damage := runtime.main.pattern.bullet.damage
	var blast := FusionLibrary.essence(&"blast")
	var extra := bullet_damage * blast.damage_scale * runtime.fusion.potency_mult()
	assert_almost_eq(float(flight.damage.get(1, 0.0)), bullet_damage + extra, 0.0001,
		"The frontal contact still blasts the exposed large hull")
	assert_eq(flight.contacts.size(), 2)


func test_splash_reaches_neighbor_hull_with_center_outside_radius() -> void:
	var at := Vector3(0, 0, 8)
	var w := WeaponLibrary.get_weapon(&"missile_spread")
	var radius := w.missile_blast_radius * runtime.UNITS
	target(1, at, &"drone", 0.1)
	target(2, at + Vector3(1.5, 0, 0), &"drone", 0.3)
	target(3, at + Vector3(2.0, 0, 0), &"drone", 0.3)
	target(4, at + Vector3(0, 0.4, 0), &"guardian", 0.3)
	runtime.space.refresh()
	RailWeaponFire.launch(runtime, w, at, Vector3.BACK, Vector3.RIGHT, 0.0, w.damage)
	assert_false(RailWeaponMotion.missile_contact(runtime, runtime.missiles.live[0]))
	assert_almost_eq(float(flight.damage.get(2, 0.0)), w.damage, 0.0001)
	runtime.layers.begin_tick(runtime, GameWorld.DT)
	runtime.layers.explode(runtime, at, radius, 3.0, Color.WHITE)
	assert_almost_eq(float(flight.damage.get(2, 0.0)), w.damage + 3.0, 0.0001)
	runtime.payloads.config.configure([&"blast"], 1.0, 0, 1.0)
	runtime.payloads.report(runtime, 1, at, 10.0, &"kinetic")
	runtime.payloads.flush(runtime)
	assert_almost_eq(float(flight.damage.get(2, 0.0)),
		w.damage + 3.0 + 10.0 * FusionLibrary.essence(&"blast").damage_scale, 0.0001)
	assert_false(flight.damage.has(3), "Non-overlapping hull is outside every splash")
	assert_false(flight.damage.has(4), "Overlap never bypasses guardian armor")


func test_exhausted_weave_budget_does_not_consume_contact() -> void:
	var at := Vector3(0, 0, 8)
	target(1, at)
	target(2, at)
	runtime.space.refresh()
	var p := runtime.woven.acquire(&"weave", at)
	p.damage = 2.0
	p.pierce = 1
	runtime.layers.budget = 0
	assert_true(RailWeaponMotion.collide(runtime, p))
	assert_true(p.hit.is_empty())
	assert_eq(p.pierce, 1)
	assert_true(flight.damage.is_empty())
	runtime.layers.budget = 1
	assert_true(RailWeaponMotion.collide(runtime, p), "Second contact defers when the first spends the budget")
	assert_eq(p.hit.size(), 1)
	assert_eq(p.pierce, 0)
	assert_eq(flight.contacts.size(), 1)
	runtime.layers.begin_tick(runtime, GameWorld.DT)
	assert_false(RailWeaponMotion.collide(runtime, p), "The pending hit consumes the last penetration")
	assert_eq(flight.contacts.size(), 2)
	assert_almost_eq(float(flight.damage[1]), 2.0, 0.0001)
	assert_almost_eq(float(flight.damage[2]), 2.0, 0.0001)


func test_four_fixed_options_keep_forward_shots_alive() -> void:
	rules.values["option_formation"] = "fixed"
	world.controller.receiver.bar.levels[&"option"] = 4
	var limits := RearViewMode.PLAYER_LIMITS
	for xy: Vector2 in [Vector2.ZERO, limits, -limits,
			Vector2(limits.x, -limits.y), Vector2(-limits.x, limits.y)]:
		mode.player_position = Vector3(xy.x, xy.y, RearViewMode.PLAYER_DEPTH)
		mode.aim = xy
		runtime.bind(world, mode)
		run_ticks(1)
		var starts := runtime.origins.duplicate()
		assert_eq(starts.size(), 5)
		assert_almost_eq(absf(starts[4].y - mode.player_position.y),
			2.0 * OptionTrail.FIXED_VERTICAL_STEP * runtime.UNITS, 0.0001,
			"The outer formation keeps its authored spacing")
		run_ticks(20, false)
		assert_eq(runtime.bullets.live.size(), 5, "Every valid option corridor stays open")
		for origin: Vector3 in starts:
			var found := false
			for p in runtime.bullets.live:
				if p.origin == origin:
					found = true
					assert_gt(float(p.position.z), origin.z + 5.0)
			assert_true(found, "Surviving shot from " + str(origin))


func test_steered_spread_missile_fragments_have_equal_speed_and_spacing() -> void:
	equip("missile_spread")
	run_ticks(1)
	var parent := runtime.missiles.live[0]
	var launch_heading: Vector3 = parent.velocity.normalized()
	target(1, Vector3(4, 0.8, 5))
	runtime.space.refresh()
	for _i in 15:
		RailWeaponMotion.move_missile(runtime, parent, GameWorld.DT)
	var heading: Vector3 = parent.velocity.normalized()
	assert_gt(launch_heading.angle_to(heading), 0.3, "Substantial steering precedes the burst")
	mode.rail_space.positions[mode.rail_space.find_id(1)] = parent.position
	parent.previous = parent.position
	assert_false(RailWeaponMotion.missile_contact(runtime, parent))
	var fragments: Array[Vector3] = []
	for p in runtime.missiles.live:
		if not bool(p.fragment):
			continue
		var velocity: Vector3 = p.velocity
		fragments.append(velocity.normalized())
		assert_almost_eq(velocity.length(), runtime.main.missile_speed * runtime.UNITS *
			MissileSwarm.FRAGMENT_SPEED_SCALE, 0.0001)
		assert_almost_eq(p.direction.dot(p.side), 0.0, 0.0001)
	assert_eq(fragments.size(), MissileSwarm.FRAGMENT_COUNT)
	assert_almost_eq(fragments[0].dot(heading), 1.0, 0.0001)
	for i in fragments.size():
		assert_almost_eq(fragments[i].angle_to(fragments[(i + 1) % fragments.size()]),
			TAU / MissileSwarm.FRAGMENT_COUNT, 0.0001)


func _start_swap_run() -> RunController:
	runtime.close()
	var scene := preload("res://src/core/main.tscn").instantiate()
	add_child_autofree(scene)
	var controller := scene.get_node("RunController") as RunController
	controller.profile.read_only = true
	controller.autoplay = true
	controller.tutorial_pending = false
	controller.start_run(7)
	world = controller.world
	world.set_physics_process(false)
	for slot in [&"double", &"laser", &"missile"]:
		world.controller.receiver.bar.levels[slot] = 0
	var upgrade := UpgradeDef.new()
	upgrade.id = &"rail_test"
	upgrade.effects = {"shot_weapon": "rail"}
	controller.run.rack.install(1, upgrade)
	controller.run.rack.slots[1].from_capsules.assign([&"freeze"])
	world.weapon_rack.cooldown = 0.0
	runtime.bind(world, mode)
	return controller


func test_tunnel_swap_bonus_is_spent_once_across_return() -> void:
	LayerBalance.forced_scale = 1.0
	var controller := _start_swap_run()
	var intent := PlayerIntent.new()
	intent.swap = true
	intent.fire = true
	runtime.step(intent, GameWorld.DT)
	assert_eq(world.weapon_rack.active, 1)
	assert_gt(runtime.woven.live.size(), 0)
	for p in runtime.woven.live:
		assert_eq(p.element_scale, WeaponRack.ELEMENT_BOOST)
	var side := world.controller.weapons
	assert_eq(side.swap_volleys, 0, "Rail spent the authoritative side counter")
	var weapon := runtime.main
	runtime.close()
	side.weave_sim.reset()
	side.weave_view._gap = 0.0
	side.weave_view.note_shot(side, weapon, Vector2(80, 360))
	assert_gt(side.weave_sim.live_count, 0, "Exercise the actual side volley after return")
	assert_eq(side.weave_sim.first_element_scale(), 1.0)
	controller.return_to_title()


func test_tunnel_round_trip_swaps_park_the_current_build_summary() -> void:
	LayerBalance.forced_scale = 1.0
	var controller := _start_swap_run()
	var first := runtime.weave.compact()
	var time := world.ctx.time
	var intent := PlayerIntent.new()
	intent.swap = true
	runtime.step(intent, GameWorld.DT)
	var second := runtime.weave.compact()
	assert_ne(first, second)
	assert_eq(world.weapon_rack.slots[0].summary, first)
	assert_eq(world.controller.weapons.weave.compact(), second)
	run_ticks(28, false)
	runtime.step(intent, GameWorld.DT)
	assert_eq(world.weapon_rack.active, 0)
	assert_eq(world.weapon_rack.slots[1].summary, second, "B parks B's build, not entry A")
	assert_eq(runtime.weave.compact(), first)
	assert_eq(world.ctx.time, time)
	var side := world.controller.weapons
	var weapon := runtime.main
	runtime.close()
	assert_eq(side.swap_volleys, 1, "An unspent tunnel bonus survives return")
	side.weave_sim.reset()
	side.weave_view._gap = 0.0
	side.weave_view.note_shot(side, weapon, Vector2(80, 360))
	assert_eq(side.weave_sim.first_element_scale(), WeaponRack.ELEMENT_BOOST)
	assert_eq(side.swap_volleys, 0)
	controller.return_to_title()


func test_laser_burn_damage_continues_after_release() -> void:
	equip("laser")
	target(1, Vector3(0, 0, 8))
	var time := world.ctx.time
	rules.values["damage_mult"] = 2.0
	run_ticks(1)
	var direct := runtime.main.damage * GameWorld.DT * 2.0
	assert_almost_eq(float(flight.damage[1]), direct, 0.0001)
	assert_true(runtime.statuses.status_for(1).is_active(StatusEffects.Kind.BURN))
	run_ticks(60, false)
	var expected := direct + CombatFeel.BURN_DPS * CombatFeel.BURN_DURATION_S
	assert_almost_eq(float(flight.damage[1]), expected, 0.0001,
		"Burn persists for one second and does not inherit direct-damage multipliers")
	assert_false(runtime.statuses.status_for(1).is_active(StatusEffects.Kind.BURN))
	run_ticks(60, false)
	assert_almost_eq(float(flight.damage[1]), expected, 0.0001)
	assert_eq(world.ctx.time, time)
	assert_true(world.feel._enemy_status.is_empty(), "Rail statuses do not tick the suspended side world")
	runtime.close()
	assert_true(runtime.statuses.racks.is_empty())


func test_arc_status_spread_matches_combat_feel_without_secondary_damage() -> void:
	equip("arc")
	var positions: Array[Vector3] = [Vector3(0, 0, 8), Vector3(3, 0, 9),
		Vector3(-3, 0, 9), Vector3(0, 0, 12)]
	var entities: Array[Entity] = []
	for i in positions.size():
		target(i + 1, positions[i])
		var entity := Entity.new()
		entity.serial = i + 1
		world.add_child(entity)
		entity.position = Vector2(positions[i].z, positions[i].x) / runtime.UNITS
		world.ctx.enemies.append(entity)
		entities.append(entity)
	run_ticks(1, false)
	var arc := runtime.main.duplicate() as WeaponDef
	arc.chain_hops = 0
	RailWeaponFire.fire(runtime, arc)
	world.feel.note_weapon_hit(entities[0], arc.essence, arc.damage)
	assert_eq(runtime.statuses.chain_queries, 1)
	assert_eq(flight.contacts.size(), 1, "Shock propagation adds statuses, not direct damage")
	for i in entities.size():
		var side := world.feel.status_for(entities[i])
		var rail := runtime.statuses.status_for(i + 1)
		assert_not_null(side)
		assert_not_null(rail)
		if side == null or rail == null:
			continue
		assert_eq(rail.to_dict(), side.to_dict(), "Match actual CombatFeel status state")
		assert_true(rail.is_active(StatusEffects.Kind.SHOCK))
		assert_true(rail.is_active(StatusEffects.Kind.SLOW))
		assert_eq(runtime.space.position(i + 1), positions[i], "Slow is tracked, as on the side")
	run_ticks(60, false)
	for i in entities.size():
		var side := world.feel.status_for(entities[i])
		for _tick in 60:
			side.tick(GameWorld.DT)
		assert_eq(runtime.statuses.status_for(i + 1).to_dict(), side.to_dict())
	assert_eq(flight.contacts.size(), 1)


func test_weave_chain_matches_side_hops_with_two_surviving_targets() -> void:
	var at := Vector3(0, 0, 8)
	target(1, at)
	target(2, at + Vector3(1, 0, 0))
	runtime.space.refresh()
	runtime.layers.begin_tick(runtime, GameWorld.DT)
	runtime.layers.fx.chain(runtime, runtime.layers, at, 1, 10.0, 4, Color.WHITE)
	var combat := CombatSpace.new()
	var context := WorldContext.new()
	context.combat = combat
	var hits: Array[Dictionary] = []
	context.damage_handler = func(hb: Hitbox, amount: float, _at: Vector2) -> void:
		hits.append({"id": hb.entity().serial, "damage": amount})
	var root := Node2D.new()
	add_child_autofree(root)
	var entities: Array[Entity] = []
	for i in 2:
		var entity := EnemyFactory.build(preload("res://data/enemies/spinner.tres"), Vector2(i * 40, 0))
		entity.serial = i + 1
		root.add_child(entity)
		for hb in entity.get_components(Hitbox):
			(hb as Hitbox).attach(combat)
		entities.append(entity)
	var side := LayerSim.new()
	side._budget = LayerBalance.MAX_PROCS_PER_TICK
	side.fx.chain(Vector2.ZERO, 1, 10.0, 4, 0, context)
	assert_eq(hits.size(), 4, "The real side chain returns to surviving prior targets")
	assert_eq(flight.contacts.size(), hits.size())
	var expected_ids := [2, 1, 2, 1]
	for i in mini(hits.size(), flight.contacts.size()):
		assert_eq(flight.contacts[i].id, expected_ids[i])
		assert_eq(flight.contacts[i].id, hits[i].id)
		assert_almost_eq(float(flight.contacts[i].damage), float(hits[i].damage), 0.0001)
	for entity in entities:
		entity.free()
	combat.dispose()
	side.fx.sim = null
