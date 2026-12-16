extends GutTest
## WI-RAIL: the pinned executor driving native rail facts, pools and damage.


class Pilot:
	extends RefCounted
	var auto_fire := true

	func read(_ctx: WorldContext, _buy: bool) -> PlayerIntent:
		return PlayerIntent.new()


class TunnelPilot:
	extends RefCounted
	var auto_fire := true
	var intent := PlayerIntent.new()

	func read(_ctx: WorldContext, _buy: bool) -> PlayerIntent:
		return intent


var world: GameWorld
var mode: RearViewMode
var flight: CampaignFlight
var runtime: RailWeapons
var rules: RuleSet
var old_scale: float


func before_each() -> void:
	old_scale = LayerBalance.forced_scale
	LayerBalance.forced_scale = 0.0
	rules = RuleSet.new()
	world = GameWorld.new()
	add_child_autofree(world)
	world.setup_run(preload("res://data/power_bar/classic.tres"), rules, 3, Pilot.new())
	var run := RunState.new(7)
	world.weapon_rack = run.rack
	world.controller.weapons.bind_rack(run.rack, run.run_seed)
	world.ctx.rules = rules
	world.set_physics_process(false)
	mode = RearViewMode.new()
	add_child_autofree(mode)
	flight = CampaignFlight.new(&"level_1", 7)
	mode.flight = flight
	mode.transition.phase = RearTransition.Phase.ACTIVE
	mode._health_current = 5.0
	mode._health_state = {"current": 5.0}
	runtime = RailWeapons.new()
	mode.weapons = runtime
	runtime.bind(world, mode)


func after_each() -> void:
	runtime.close()
	LayerBalance.forced_scale = old_scale


func _install(id: StringName, slot: int = 0, evolutions: Array[StringName] = []) -> void:
	assert_true(world.weapon_rack.slots[slot].set_archetype(id, evolutions))


func _target(id: int, at: Vector3, kind: StringName = &"drone", hp: float = 1000.0) -> void:
	mode.rail_space.spawn(id, at, Vector3.ZERO, 0.4)
	mode.entity_kinds[id] = kind
	flight.sprites[id] = "miniboss_idle" if kind == &"guardian" else "drone_a"
	flight.target_hp[id] = hp
	if kind == &"guardian":
		flight.guardian_id = id
		flight.guardian_hp = hp
	runtime.space.refresh()


func _shot(id: int) -> void:
	mode.rail_space.spawn(id, mode.player_position + Vector3(0, 0, 0.5),
		Vector3(0, 0, -1.0), 0.15)
	mode.entity_kinds[id] = &"obstacle"
	flight.sprites[id] = "shot_reflectable"


func _reflection(id: int, perfect: bool = true) -> Dictionary:
	return {"id": id, "pos": Vector2(40, 0), "vel": Vector2.LEFT * 40,
		"interaction": ProjectileClass.Kind.REFLECTABLE, "radius": 6.0,
		"hostile": true, "perfect": perfect, "tick": 0}


func _run_ticks(count: int, fire: bool = false, charge: bool = false) -> void:
	var intent := PlayerIntent.make(Vector2.ZERO, fire, false)
	intent.charge = charge
	for _index in count:
		runtime.step(intent, GameWorld.DT)


func _hold_waves(_dt: float, _alive: int) -> void:
	pass


func _release_solar(stage: int) -> void:
	var executor := world.controller.weapons.archetype_executor
	executor.begin_tick(GameWorld.DT, world.weapon_rack.active)
	assert_true(executor.release_charge({"stage": stage}))
	runtime.archetype.sync()
	executor.end_tick()


func _accepted_sequence(history: Array[Dictionary]) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for row in history:
		if int(row.get("result", -1)) != EffectBudget.ACCEPTED:
			continue
		if StringName(String(row.get("effect_id", ""))) not in [&"beam", &"sunline"]:
			continue
		out.append({"effect": row.get("effect_id"), "kind": row.get("damage_kind"),
			"damage": row.get("damage")})
	return out


func _solar_beam(solar: SolarLanceBehaviour) -> Dictionary:
	return solar._beam


func _solar_primitive(effect_id: StringName) -> Dictionary:
	for primitive in runtime.effects.live:
		var cause: Dictionary = primitive.get("cause", {})
		if cause.get("archetype_id", &"") == &"solar_lance" \
				and cause.get("effect_id", &"") == effect_id:
			return primitive
	return {}


func _horizontal_solar_sequence() -> Array[Dictionary]:
	var side_world := GameWorld.new()
	add_child_autofree(side_world)
	side_world.setup_run(preload("res://data/power_bar/classic.tres"), RuleSet.new(), 3, Pilot.new())
	var run := RunState.new(7)
	side_world.weapon_rack = run.rack
	side_world.controller.weapons.bind_rack(run.rack, run.run_seed)
	side_world.set_physics_process(false)
	assert_true(side_world.weapon_rack.slots[0].set_archetype(&"solar_lance"))
	var definition := EnemyDef.new()
	definition.id = &"rail_order_target"
	definition.display_name = "Rail Order Target"
	definition.hp = 1000.0
	definition.hitbox_radius = 12.0
	var target := EnemyFactory.build(definition,
		side_world.player.global_position + Vector2(220, 0))
	side_world._add_entity(target)
	var executor := side_world.controller.weapons.archetype_executor
	executor.begin_tick(GameWorld.DT, 0)
	assert_true(executor.release_charge({"stage": 3}))
	executor.end_tick()
	for _index in 6:
		executor.begin_tick(GameWorld.DT, 0)
		executor.end_tick()
	var sequence := _accepted_sequence(executor.budget.history())
	executor.close(&"test")
	return sequence


func test_rail_and_horizontal_solar_emit_same_ordered_effect_sequence() -> void:
	_install(&"solar_lance")
	_target(1, mode.player_position + Vector3(0, 0, 8))
	_release_solar(3)
	_run_ticks(6)
	var rail := _accepted_sequence(world.controller.weapons.archetype_executor.budget.history())
	var horizontal := _horizontal_solar_sequence()
	assert_eq(rail, horizontal)
	assert_eq(rail.size(), 1)
	assert_almost_eq(float(rail[0]["damage"]), 29.4, 0.0001)


func test_rail_mirror_counters_use_existing_pool_and_damage_attribution() -> void:
	_install(&"mirror_engine")
	runtime.archetype.record_reflection(_reflection(91))
	_run_ticks(1)
	_target(2, mode.player_position + Vector3(0, 0, 1.5), &"drone", 100.0)
	_run_ticks(1, true)
	assert_eq(runtime.bullets.live.size(), 1)
	var shot := runtime.bullets.live[0]
	var cause := shot.get("cause", {}) as Dictionary
	var event := cause.get("event") as EffectEvent
	assert_not_null(event)
	assert_eq(event.source_id, world.player.get_instance_id())
	assert_eq(event.archetype_id, &"mirror_engine")
	assert_almost_eq(event.damage, 9.0, 0.0001)
	assert_eq(int(cause.get("slot", -1)), 0)
	_run_ticks(20)
	assert_almost_eq(float(flight.target_hp.get(2, 0.0)), 91.0, 0.0001)
	assert_eq(world.controller.weapons.archetype_executor.budget.secondary_count, 0)
	assert_eq(runtime.payloads.procs, 0, "Archetype contacts never report ordinary Fusion")
	assert_eq(runtime.layers.procs, 0, "Archetype contacts never report ordinary Weave")


func test_guardian_rejects_archetype_damage_outside_weakpoint() -> void:
	_install(&"mirror_engine")
	_target(42, mode.player_position + Vector3(0, 0, 8), &"guardian", 10.0)
	var event := EffectEvent.new()
	event.archetype_id = &"mirror_engine"
	event.effect_id = &"mirror_counter"
	event.target_id = 42
	event.damage = 20.0
	var rejected := runtime.archetype.apply_damage(event)
	assert_false(bool(rejected["accepted"]))
	assert_eq(float(flight.target_hp[42]), 10.0)
	assert_eq(runtime.damage_dealt, 0.0)
	flight.sprites[42] = "miniboss_weakpoint"
	var accepted := runtime.archetype.apply_damage(event)
	assert_true(bool(accepted["accepted"]))
	assert_true(bool(accepted["killed"]))
	assert_almost_eq(float(accepted["damage"]), 10.0, 0.0001)
	assert_almost_eq(float(accepted["overkill"]), 10.0, 0.0001)
	assert_almost_eq(runtime.damage_dealt, 10.0, 0.0001)
	assert_almost_eq(flight.damage_total, 10.0, 0.0001)


func test_real_rail_reflection_fact_captures_once_and_marks_perfect_boundary() -> void:
	_install(&"mirror_engine")
	_shot(901)
	var press := PlayerIntent.new()
	press.parry = true
	flight.steer(mode, press)
	flight.step(mode, 1)
	runtime.step(PlayerIntent.new(), GameWorld.DT)
	assert_true(bool(flight.last_reflection.get("perfect", false)))
	assert_eq(int(flight.last_reflection.get("tick", -1)), 1)
	var mirror := world.controller.weapons.archetype_executor.behaviour_for(0) as MirrorEngineBehaviour
	assert_eq(int(mirror.counters()["stored"]), 1)
	assert_almost_eq(float(mirror.counters()["stored_energy"]), 1.5, 0.0001)
	runtime.step(PlayerIntent.new(), GameWorld.DT)
	assert_eq(int(mirror.counters()["stored"]), 1, "The removed rail id cannot capture twice")
	flight = CampaignFlight.new(&"level_1", 7)
	mode.flight = flight
	runtime.bind(world, mode)
	press = PlayerIntent.new()
	press.parry = true
	flight.steer(mode, press)
	for index in 5:
		flight.step(mode, 10 + index)
		runtime.step(PlayerIntent.new(), GameWorld.DT)
	_shot(902)
	flight.step(mode, 15)
	runtime.step(PlayerIntent.new(), GameWorld.DT)
	assert_false(bool(flight.last_reflection.get("perfect", true)),
		"5/60 s is beyond the authoritative 0.08 s perfect boundary")
	assert_eq(int(mirror.counters()["stored"]), 2)
	assert_almost_eq(float(mirror.counters()["stored_energy"]), 2.5, 0.0001)


func test_rail_charge_consumes_solar_release_once_without_generic_volley() -> void:
	_install(&"solar_lance")
	_target(7, mode.player_position + Vector3(0, 0, 8))
	_run_ticks(90, true, true)
	_run_ticks(1, true, false)
	assert_eq(runtime.charge_wiring.model.release_count, 1)
	assert_eq(int(runtime.charge_wiring.last_payload.get("stage", 0)), 3)
	assert_eq(runtime.bullets.live.size(), 0, "Solar consumed the release before the generic volley")
	var solar := world.controller.weapons.archetype_executor.behaviour_for(0) as SolarLanceBehaviour
	var beam := solar.snapshot()["beam"] as Dictionary
	assert_eq(int(beam.get("stage", 0)), 3)
	assert_true(bool(beam.get("overload", false)))
	assert_eq(runtime.payloads.procs, 0)


func test_solar_reticle_motion_preserves_turn_rate_and_primitive_damage_geometry() -> void:
	_install(&"solar_lance")
	var launch := mode.player_position
	var final_angle := SolarLanceBehaviour.AIM_SPEED_RADIANS_PER_SECOND * GameWorld.DT * 6.0
	var on_ray := launch + Vector3(sin(final_angle), 0, cos(final_angle)) * 8.0
	var desired_angle := Vector2(14, 9).angle()
	var off_ray := launch + Vector3(sin(desired_angle), 0, cos(desired_angle)) * 8.0
	_target(60, on_ray)
	_target(61, off_ray)
	_release_solar(1)
	mode.aim.x = 2.0
	_run_ticks(6)
	var solar := world.controller.weapons.archetype_executor.behaviour_for(0) as SolarLanceBehaviour
	var beam := _solar_beam(solar)
	var behaviour_aim := beam.get("aim", Vector2.ZERO) as Vector2
	assert_almost_eq(behaviour_aim.angle(), final_angle, 0.0001,
		"The moved reticle cannot bypass Solar's shared angular speed")
	assert_almost_eq(float(flight.target_hp[60]), 1000.0 - 7.0 * 1.6, 0.0001)
	assert_eq(float(flight.target_hp[61]), 1000.0, "The full new-reticle ray is not a hidden instant hit")
	var primitive := _solar_primitive(&"beam")
	assert_false(primitive.is_empty())
	var rendered := ((primitive.to as Vector3) - (primitive.from as Vector3)).normalized()
	assert_true(rendered.is_equal_approx(Vector3(sin(final_angle), 0, cos(final_angle))),
		"The rendered beam and accepted native segment use the same limited aim")


func test_solar_vertical_miss_and_moved_hull_keep_sunline_world_fixed() -> void:
	_install(&"solar_lance", 0, [SolarLanceBehaviour.HELIOCENTRIC_OATH])
	var launch := mode.player_position
	_target(70, launch + Vector3.BACK * 8.0)
	_target(71, launch + Vector3.BACK * 8.0 + Vector3.UP * 4.0)
	_release_solar(3)
	_run_ticks(1)
	var sunline := _solar_primitive(&"sunline")
	assert_false(sunline.is_empty())
	var fixed_from := sunline.from as Vector3
	var fixed_to := sunline.to as Vector3
	mode.player_position += Vector3(1.0, 0.5, 0.0)
	mode.aim.x = 2.0
	_run_ticks(5)
	var beam_primitive := _solar_primitive(&"beam")
	sunline = _solar_primitive(&"sunline")
	assert_true((beam_primitive.from as Vector3).is_equal_approx(mode.player_position),
		"The primary beam follows the current hull")
	assert_true((sunline.from as Vector3).is_equal_approx(fixed_from))
	assert_true((sunline.to as Vector3).is_equal_approx(fixed_to),
		"The admitted sunline does not inherit the moved hull or reticle")
	var solar := world.controller.weapons.archetype_executor.behaviour_for(0) as SolarLanceBehaviour
	var beam := _solar_beam(solar)
	assert_eq(beam.get("aim") as Vector2, Vector2.RIGHT, "Overload keeps its launch aim")
	assert_true(((beam_primitive.to as Vector3) - (beam_primitive.from as Vector3)).normalized().is_equal_approx(Vector3.BACK))
	assert_almost_eq(float(flight.target_hp[70]), 1000.0 - 29.4 * 0.25, 0.0001,
		"Only the stationary sunline reaches the original centreline")
	assert_eq(float(flight.target_hp[71]), 1000.0,
		"Dropping the up axis in the 2D context cannot authorize a native 3D hit")
	assert_almost_eq(runtime.damage_dealt, 29.4 * 0.25, 0.0001)
	assert_eq(runtime.hits_landed, 1)


func test_transition_close_cancels_continuous_output_and_releases_secondaries() -> void:
	_install(&"solar_lance", 0, [SolarLanceBehaviour.HELIOCENTRIC_OATH])
	_release_solar(3)
	_run_ticks(1)
	var executor := world.controller.weapons.archetype_executor
	assert_eq(executor.budget.secondary_count, 1)
	var owned := 0
	for primitive in runtime.effects.live:
		if not (primitive.get("cause", {}) as Dictionary).is_empty():
			owned += 1
	assert_eq(owned, 2)
	mode.transition.phase = RearTransition.Phase.ENTER
	_run_ticks(1)
	assert_eq(executor.budget.secondary_count, 0)
	assert_eq(runtime.effects.live.size(), 0)
	assert_eq(runtime.charges.live.size(), 0)
	assert_eq(int((executor.behaviour_for(0) as SolarLanceBehaviour).counters()["active_beams"]), 0)
	mode.transition.phase = RearTransition.Phase.ACTIVE
	_run_ticks(170)
	_release_solar(3)
	_run_ticks(1)
	assert_eq(executor.budget.secondary_count, 1)
	runtime.cancel_charge(&"pause")
	assert_eq(executor.budget.secondary_count, 0)
	assert_eq(runtime.effects.live.size(), 0)
	runtime.close()
	runtime.close()
	assert_eq(runtime.primitives.size(), 0)
	assert_eq(executor.budget.secondary_count, 0)


func test_swap_and_return_do_not_duplicate_causes_or_spend_swap_bonus_twice() -> void:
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
	_install(&"mirror_engine", 0)
	_install(&"solar_lance", 1)
	world.weapon_rack.slots[1].from_capsules.assign([&"freeze"])
	runtime.bind(world, mode)
	var executor := world.controller.weapons.archetype_executor
	runtime.archetype.record_reflection(_reflection(777))
	_run_ticks(1)
	var mirror := executor.behaviour_for(0) as MirrorEngineBehaviour
	assert_eq(int(mirror.counters()["stored"]), 1)
	var before := world.weapon_rack.mechanic_tick
	var swap := PlayerIntent.new()
	swap.swap = true
	runtime.step(swap, GameWorld.DT)
	assert_eq(world.weapon_rack.active, 1)
	assert_eq(world.controller.weapons.archetype_executor, executor)
	assert_gt(world.weapon_rack.mechanic_tick, before)
	assert_eq(int(mirror.counters()["stored"]), 1)
	assert_eq(world.controller.weapons.swap_volleys, 1)
	assert_eq(runtime.woven.live.size(), 0, "An identity is not a compatibility Weave volley")
	runtime.close()
	assert_eq(executor._causes.size(), 0)
	assert_eq(executor.budget.secondary_count, 0)
	assert_eq(world.controller.weapons.swap_volleys, 1, "Return does not grant another bonus")
	LayerBalance.forced_scale = 1.0
	var side := world.controller.weapons
	side.weave_sim.reset()
	side.weave_view._gap = 0.0
	side.weave_view.note_shot(side, runtime.main, Vector2(80, 360))
	assert_eq(side.weave_sim.first_element_scale(), WeaponRack.ELEMENT_BOOST)
	assert_eq(side.swap_volleys, 0)
	side.weave_sim.reset()
	side.weave_view._gap = 0.0
	side.weave_view.note_shot(side, runtime.main, Vector2(80, 360))
	assert_eq(side.weave_sim.first_element_scale(), 1.0)
	controller.return_to_title()


func test_real_campaign_tunnel_enter_step_return_preserves_clock_and_shot_ownership() -> void:
	runtime.close()
	var scene := preload("res://src/core/main.tscn").instantiate()
	add_child_autofree(scene)
	var controller := scene.get_node("RunController") as RunController
	controller.profile.read_only = true
	controller.autoplay = true
	controller.tutorial_pending = false
	controller.start_run(7)
	controller.autoplay = false
	world = controller.world
	world.set_physics_process(false)
	var pilot := TunnelPilot.new()
	world.set_intent_source(pilot)
	world.step_hook = Callable(self, "_hold_waves")
	world.controller.health.invulnerable_time = 999.0
	_install(&"mirror_engine", 0)
	world.weapon_rack.slots[1].from_capsules.assign([&"freeze"])
	LayerBalance.forced_scale = 1.0
	var executor := world.controller.weapons.archetype_executor
	var before := world.weapon_rack.mechanic_tick
	var side_time := world.ctx.time
	world.director.time = world.tunnel.enter_at
	world.step(GameWorld.DT)
	assert_not_null(world.tunnel.mode, "Production director time enters the real CampaignTunnel")
	if world.tunnel.mode == null:
		return
	var tunnel_mode := world.tunnel.mode
	for _index in 120:
		if tunnel_mode.transition.phase == RearTransition.Phase.ACTIVE:
			break
		world.step(GameWorld.DT)
	assert_eq(tunnel_mode.transition.phase, RearTransition.Phase.ACTIVE)
	assert_true(executor.space is RailArchetypeSpace)
	tunnel_mode.weapons.archetype.record_reflection(_reflection(878))
	world.step(GameWorld.DT)
	var mirror := executor.behaviour_for(0) as MirrorEngineBehaviour
	assert_eq(int(mirror.counters()["stored"]), 1)
	pilot.intent.swap = true
	world.step(GameWorld.DT)
	pilot.intent.swap = false
	assert_eq(world.weapon_rack.active, 1)
	assert_eq(world.controller.weapons.swap_volleys, 1)
	assert_eq(int(mirror.counters()["stored"]), 1)
	tunnel_mode.duration = tunnel_mode.elapsed + GameWorld.DT
	world.step(GameWorld.DT)
	for _index in 240:
		if world.tunnel.mode == null:
			break
		world.step(GameWorld.DT)
	assert_null(world.tunnel.mode, "Production exit/finish/abort returns to the suspended world")
	assert_true(tunnel_mode.is_finished())
	assert_true(tunnel_mode.weapons.primitives.is_empty())
	assert_null(tunnel_mode.weapons.world)
	assert_eq(world.controller.weapons.archetype_executor, executor)
	assert_eq(int(mirror.counters()["stored"]), 1)
	assert_gt(world.weapon_rack.mechanic_tick, before)
	assert_eq(world.ctx.time, side_time, "Side time stayed suspended for the whole real tunnel")
	var returned := world.weapon_rack.mechanic_tick
	pilot.intent.fire = true
	world.step(GameWorld.DT)
	assert_eq(world.weapon_rack.mechanic_tick, returned + 1)
	assert_gt(world.ctx.time, side_time)
	assert_gt(world.bullets.count(BulletField.Team.PLAYER), 0,
		"The returned stock slot fires through the real side WeaponSystem")
	var side := world.controller.weapons
	assert_gt(side.weave_sim.live_count, 0)
	var boosted := 0
	var boosted_shots: Array[WeaveShot] = []
	for shot in side.weave_sim._pool:
		if shot.alive and shot.element_scale > 1.0:
			boosted += 1
			boosted_shots.append(shot)
	assert_gt(boosted, 0, "The actual return volley owns the single swap boost")
	assert_eq(side.swap_volleys, 0)
	for _index in 40:
		world.step(GameWorld.DT)
	var boosted_later := 0
	for shot in side.weave_sim._pool:
		if shot.alive and shot.element_scale > 1.0:
			boosted_later += 1
			assert_true(boosted_shots.has(shot), "A later real volley cannot receive a second swap boost")
	assert_lte(boosted_later, boosted)
	assert_eq(side.swap_volleys, 0)
	assert_eq(int(mirror.counters()["stored"]), 1)
	controller.return_to_title()
