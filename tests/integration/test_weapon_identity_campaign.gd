extends GutTest
## WI-RUNTIME: real draft/input/world proof for the first identity pair.

const ROUND := preload("res://data/bullets/enemy_round.tres")


class Pilot:
	extends RefCounted
	var auto_fire := true
	var intent := PlayerIntent.new()

	func read(_ctx: WorldContext, _buy: bool) -> PlayerIntent:
		var out := intent
		intent = PlayerIntent.new()
		intent.fire = out.fire
		intent.charge = out.charge
		return out


func _campaign() -> Dictionary:
	var main := add_child_autofree(load("res://src/core/main.tscn").instantiate()) as Node
	var rc := main.get_node("RunController") as RunController
	rc.profile.read_only = true
	rc.tutorial_pending = false
	rc.autoplay = true
	rc.world.set_physics_process(false)
	rc.start_run(17)
	rc.autoplay = false
	var pilot := Pilot.new()
	rc.world.set_intent_source(pilot)
	rc.world.step_hook = Callable(self, "_hold_waves")
	rc.world.controller.health.invulnerable_time = 0.0
	return {"rc": rc, "world": rc.world, "pilot": pilot}


func _hold_waves(_dt: float, _alive: int) -> void:
	pass


func _has_card(offer: Array[UpgradeDef], id: StringName) -> bool:
	return offer.any(func(card: UpgradeDef) -> bool: return card.id == id)


func _choose(rc: RunController, id: StringName, slot: int) -> void:
	var card := rc.registry.get_def(id)
	assert_not_null(card)
	rc.state = RunController.State.DRAFT
	rc._offer = [card]
	rc._draft_picker.target_slot = slot
	EventBus.upgrade_chosen.emit(id)


func _pair(rc: RunController) -> void:
	_choose(rc, &"archetype_mirror_engine", 0)
	_choose(rc, &"archetype_solar_lance", 1)


func _target(world: GameWorld, offset: Vector2 = Vector2(220, 0)) -> Entity:
	var def := EnemyDef.new()
	def.id = &"identity_target"
	def.display_name = "Identity Target"
	def.hp = 1000.0
	def.hitbox_radius = 12.0
	var entity := EnemyFactory.build(def, world.player.global_position + offset)
	world._add_entity(entity)
	return entity


func _mirror_causes(world: GameWorld) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var pool := world.bullets.pools[BulletField.Team.PLAYER]
	for index in pool.count:
		var cause := pool.causes[index] as Dictionary
		if cause.get("archetype_id", &"") == &"mirror_engine":
			out.append(cause)
	return out


func _remove_stock_shots(world: GameWorld) -> void:
	var pool := world.bullets.pools[BulletField.Team.PLAYER]
	for index in range(pool.count - 1, -1, -1):
		if (pool.causes[index] as Dictionary).is_empty():
			pool.remove(index, &"test_setup")


func _capture_with_real_parry(world: GameWorld, pilot: Pilot) -> void:
	world.bullets.spawn(ROUND, world.player.global_position + Vector2(40, 0),
		Vector2.LEFT * 40.0, BulletField.Team.ENEMY)
	pilot.intent.parry = true
	world.step(GameWorld.DT)
	for tick in 5:
		world.step(GameWorld.DT)


func test_normal_first_two_drafts_offer_mirror_then_solar() -> void:
	var registry := UpgradeRegistry.load_dir()
	var run := RunState.new(17)
	run.variety_seed = run.run_seed
	var first := run.roll_draft(registry)
	assert_true(_has_card(first, &"archetype_mirror_engine"))
	assert_true("weapon" in first[0].tags, "the original first weapon card remains")
	run.add_upgrade(registry.get_def(&"archetype_mirror_engine"))
	run.sector = 1
	var second := run.roll_draft(registry)
	assert_true(_has_card(second, &"archetype_solar_lance"))


func test_draft_installs_into_active_then_parked_slot_and_tab_swaps_real_rack() -> void:
	var fixture := _campaign()
	_pair(fixture.rc)
	assert_eq(fixture.rc.run.rack.slots[0].archetype_id, &"mirror_engine")
	assert_eq(fixture.rc.run.rack.slots[1].archetype_id, &"solar_lance")
	assert_eq(fixture.rc.run.rack.active, 0)
	var executor: ArchetypeExecutor = fixture.world.controller.weapons.archetype_executor
	fixture.rc.state = RunController.State.PLAYING
	fixture.rc._on_weapon_swap_requested()
	assert_eq(fixture.rc.run.rack.active, 1)
	assert_true(fixture.rc.run.upgrade_ids.has(&"archetype_solar_lance"))
	assert_eq(fixture.world.controller.weapons.archetype_executor, executor)
	fixture.world.step(GameWorld.DT)
	assert_true(fixture.world.controller.weapons.has_archetype_main())


func test_real_perfect_parry_captures_once_and_counter_has_source_attribution() -> void:
	var fixture := _campaign()
	_choose(fixture.rc, &"archetype_mirror_engine", 0)
	_capture_with_real_parry(fixture.world, fixture.pilot)
	assert_true(bool(fixture.world.feel.kit.last_parry.get("perfect", false)))
	var weapons: WeaponSystem = fixture.world.controller.weapons
	var mirror := weapons.archetype_executor.behaviour_for(0) as MirrorEngineBehaviour
	assert_eq(int(mirror.counters()["stored"]), 1)
	assert_almost_eq(float(mirror.counters()["stored_energy"]), 1.5, 0.0001)
	fixture.world.step(GameWorld.DT)
	assert_eq(int(mirror.counters()["stored"]), 1, "the removed id cannot capture twice")
	fixture.pilot.intent.fire = true
	fixture.world.step(GameWorld.DT)
	var causes := _mirror_causes(fixture.world)
	assert_eq(causes.size(), 1)
	var event := causes[0]["event"] as EffectEvent
	assert_eq(event.source_id, fixture.world.player.get_instance_id())
	assert_almost_eq(event.damage, 9.0, 0.0001)
	_remove_stock_shots(fixture.world)
	var target := _target(fixture.world, Vector2(90, 0))
	var before := target.health().hp
	for tick in 20:
		fixture.world.step(GameWorld.DT)
	assert_lt(target.health().hp, before, "the real counter crosses CombatSpace and loses HP")
	assert_eq(fixture.world.controller.weapons.payloads.hits, 0, "no hidden Fusion report")
	assert_eq(fixture.world.controller.weapons.payloads.procs, 0)


func test_solar_real_charge_release_reaches_overload_without_compatibility_volley() -> void:
	var fixture := _campaign()
	_choose(fixture.rc, &"archetype_solar_lance", 0)
	var target := _target(fixture.world)
	var weapons: WeaponSystem = fixture.world.controller.weapons
	fixture.pilot.intent.fire = true
	fixture.pilot.intent.charge = true
	for tick in 90:
		fixture.world.step(GameWorld.DT)
		fixture.pilot.intent.fire = true
		fixture.pilot.intent.charge = true
	fixture.pilot.intent.charge = false
	fixture.pilot.intent.fire = true
	fixture.world.step(GameWorld.DT)
	assert_eq(int(weapons.last_staged_payload.get("stage", 0)), 3)
	assert_eq(fixture.world.feel.kit.charge_shots, 0)
	assert_eq(fixture.world.feel.kit.charge_heat_calls, 0)
	assert_eq(fixture.world.feel.kit.staged_heat_calls, 1)
	var solar := weapons.archetype_executor.behaviour_for(0) as SolarLanceBehaviour
	var beam := solar.snapshot()["beam"] as Dictionary
	assert_eq(int(beam["stage"]), 3)
	assert_true(bool(beam["overload"]))
	var before := target.health().hp
	for tick in 6:
		fixture.world.step(GameWorld.DT)
	assert_almost_eq(before - target.health().hp, 29.4, 0.001,
		"one authoritative overload damage tick")
	assert_eq(weapons.payloads.hits, 0)
	assert_eq(weapons.payloads.procs, 0)


func test_charge_cancel_swap_typing_modal_and_pause_emit_no_release() -> void:
	var fixture := _campaign()
	_choose(fixture.rc, &"archetype_solar_lance", 0)
	_choose(fixture.rc, &"archetype_mirror_engine", 1)
	var weapons: WeaponSystem = fixture.world.controller.weapons
	for reason in [&"swap", &"modal", &"typing", &"pause"]:
		fixture.pilot.intent.fire = true
		fixture.pilot.intent.charge = true
		for tick in 20:
			fixture.world.step(GameWorld.DT)
			fixture.pilot.intent.fire = true
			fixture.pilot.intent.charge = true
		var releases := weapons.staged_releases
		var compatibility: int = fixture.world.feel.kit.charge_shots
		match reason:
			&"swap":
				fixture.rc.state = RunController.State.PLAYING
				fixture.rc._on_weapon_swap_requested()
			&"modal":
				fixture.rc._set_typing_modal(true)
			&"typing":
				fixture.world.feel.kit.cancel_charge(&"typing")
			&"pause":
				var event := InputEventAction.new()
				event.action = &"pause"
				event.pressed = true
				fixture.rc.state = RunController.State.PLAYING
				fixture.rc._unhandled_input(event)
		assert_eq(weapons.staged_releases, releases, "%s did not release" % reason)
		assert_eq(fixture.world.feel.kit.charge_shots, compatibility)
		assert_eq(weapons.charge_wiring.model.current_stage(), 0)
		if reason == &"swap":
			fixture.rc.run.rack.cooldown = 0.0
			fixture.rc._on_weapon_swap_requested()
		elif reason == &"modal":
			fixture.rc._set_typing_modal(false)
		elif reason == &"pause":
			get_tree().paused = false
			EventBus.pause_toggled.emit(false)
		fixture.pilot.intent.charge = false
		fixture.world.step(GameWorld.DT)
		await get_tree().process_frame


func test_snapshot_restores_two_archetypes_without_duplicating_output() -> void:
	var fixture := _campaign()
	_pair(fixture.rc)
	_capture_with_real_parry(fixture.world, fixture.pilot)
	var snapshot := RunSnapshot.capture(fixture.rc.run)
	var restored := RunSnapshot.restore(RunSnapshot.from_json(RunSnapshot.to_json(snapshot)))
	assert_not_null(restored, str(RunSnapshot.last_errors))
	fixture.rc._start_resumed(restored)
	fixture.world = fixture.rc.world
	# Resume creates live human input; keep this fixture independent of saved auto-fire.
	fixture.pilot = Pilot.new()
	fixture.world.set_intent_source(fixture.pilot)
	fixture.world.step_hook = Callable(self, "_hold_waves")
	assert_eq(restored.rack.slots[0].archetype_id, &"mirror_engine")
	assert_eq(restored.rack.slots[1].archetype_id, &"solar_lance")
	var weapons: WeaponSystem = fixture.world.controller.weapons
	var mirror := weapons.archetype_executor.behaviour_for(0) as MirrorEngineBehaviour
	assert_eq(int(mirror.counters()["stored"]), 1)
	assert_true(_mirror_causes(fixture.world).is_empty())
	fixture.world.step(GameWorld.DT)
	assert_true(_mirror_causes(fixture.world).is_empty(), "restore emits no phantom counter")
	assert_eq(int(mirror.counters()["stored"]), 1, "idle preserves the restored capture")
	fixture.pilot.intent.fire = true
	fixture.world.step(GameWorld.DT)
	assert_eq(_mirror_causes(fixture.world).size(), 1, "explicit fire releases the saved capture once")
	assert_eq(int(mirror.counters()["stored"]), 0)
	fixture.world.step(GameWorld.DT)
	assert_eq(_mirror_causes(fixture.world).size(), 1, "held fire cannot duplicate the spent capture")


func test_normal_campaign_tunnel_round_trip_keeps_executor_store_and_clock() -> void:
	var fixture := _campaign()
	_choose(fixture.rc, &"archetype_mirror_engine", 0)
	_capture_with_real_parry(fixture.world, fixture.pilot)
	var executor: ArchetypeExecutor = fixture.world.controller.weapons.archetype_executor
	var before: int = fixture.rc.run.rack.mechanic_tick
	fixture.world.controller.shield_hp = 16
	fixture.world.director.time = fixture.world.tunnel.enter_at
	fixture.world.step(GameWorld.DT)
	assert_not_null(fixture.world.tunnel.mode)
	var mode: RearViewMode = fixture.world.tunnel.mode
	mode.duration = mode.elapsed + GameWorld.DT
	# Both the normal enter and exit transitions must finish before side time resumes.
	for tick in 120:
		if fixture.world.tunnel.mode == null:
			break
		fixture.world.step(GameWorld.DT)
	assert_null(fixture.world.tunnel.mode)
	assert_eq(fixture.world.controller.weapons.archetype_executor, executor)
	var mirror := executor.behaviour_for(0) as MirrorEngineBehaviour
	assert_eq(int(mirror.counters()["stored"]), 1)
	assert_gte(fixture.rc.run.rack.mechanic_tick, before)
	var returned: int = fixture.rc.run.rack.mechanic_tick
	fixture.world.step(GameWorld.DT)
	assert_eq(fixture.rc.run.rack.mechanic_tick, returned + 1)
