extends GutTest
## WI-FREEPLAY session contract: real WeaponSystem/rack/Fusion/Weave builds,
## two different primaries with real swap, selections survive swap, resets
## clear transient shots and keep builds, targets stay bounded, real parry
## works through the vulnerable contact path, and the editor blocks inputs.

const LAYOUT := preload("res://data/power_bar/classic.tres")


class Pilot:
	extends RefCounted
	var move := Vector2.ZERO
	var fire := false
	var swap := false
	var parry := false
	var charge := false
	var lock_on := false
	var dash := false
	var bomb := false
	var power := false
	var focus := false
	var overdrive := false

	func read(_world: WorldContext, _can_activate: bool) -> PlayerIntent:
		var intent := PlayerIntent.make(move, fire, power)
		intent.swap = swap
		intent.parry = parry
		intent.charge = charge
		intent.lock_on = lock_on
		intent.dash = dash
		intent.bomb = bomb
		intent.focus = focus
		intent.overdrive = overdrive
		swap = false
		parry = false
		dash = false
		bomb = false
		power = false
		overdrive = false
		return intent


class Recorder:
	extends RefCounted
	var fired: Array[String] = []

	func on_fired(weapon_id: StringName, _at: Vector2) -> void:
		fired.append(String(weapon_id))


class AutoPilot:
	extends RefCounted
	var auto_fire := true

	func read(_world: WorldContext, _can_activate: bool) -> PlayerIntent:
		return PlayerIntent.make(Vector2.ZERO, false, false)


class ReplacementRecorder:
	extends RefCounted
	var calls: Array[Dictionary] = []
	var rack: WeaponRack

	func on_replaced(slot: int, previous: WeaponBuild, next: WeaponBuild) -> void:
		calls.append({
			"slot": slot,
			"previous": previous,
			"next": next,
			"slot_is_next": rack != null and rack.slots[slot] == next,
		})


func after_each() -> void:
	get_tree().paused = false
	for action in ["fire", "weapon_swap", "parry", "charge", "move_right", "focus", "lock_on"]:
		if InputMap.has_action(action) and Input.is_action_pressed(action):
			Input.action_release(action)


func _names(values: Array) -> Array[StringName]:
	var out: Array[StringName] = []
	for value in values:
		out.append(StringName(String(value)))
	return out


func _step(world: GameWorld, seconds: float) -> void:
	for _i in int(round(seconds * 60.0)):
		world.step(GameWorld.DT)


func _boot(source: Variant) -> Dictionary:
	var world: GameWorld = add_child_autofree(GameWorld.new())
	world.set_physics_process(false)
	var run := RunState.new(TrainingSession.SEED)
	world.setup_run(LAYOUT, run.rules(), 3, source, false, true)
	world.weapon_rack = run.rack
	world.controller.weapons.bind_rack(run.rack, run.run_seed)
	world.begin_sector(StageDef.new(), run.rules(), run.sector_rng(), 0)
	var session: WeaponLabSession = WeaponLabSession.new()
	world.add_child(session)
	return {"world": world, "run": run, "session": session, "source": source}


func test_attach_defaults_to_rail_a_and_arc_b_and_durable_target() -> void:
	var pilot := Pilot.new()
	var fixture := _boot(pilot)
	var world := fixture["world"] as GameWorld
	var run := fixture["run"] as RunState
	var session := fixture["session"] as WeaponLabSession
	assert_true(session.attach(world, run))
	assert_eq(run.rack.active, 0)
	assert_eq(session.config.builds[0].primary, &"rail")
	assert_eq(session.config.builds[1].primary, &"arc")
	assert_eq(run.rack.slots[0].label, "A")
	assert_eq(run.rack.slots[1].label, "B")
	assert_eq(world.controller.weapons.fusion.primary, &"rail")
	assert_eq(world.ctx.rules.s("shot_weapon"), "rail")
	assert_not_null(session.targets_controller())
	assert_eq(session.targets_controller().scenario, WeaponLabTargets.SCENARIO_DURABLE)
	assert_eq(world.ctx.enemies.size(), 1)
	assert_true(session.safe_mode)


func test_invalid_apply_fails_without_touching_config_or_live_gun() -> void:
	var pilot := Pilot.new()
	var fixture := _boot(pilot)
	var world := fixture["world"] as GameWorld
	var run := fixture["run"] as RunState
	var session := fixture["session"] as WeaponLabSession
	assert_true(session.attach(world, run))
	var bad := WeaponLabConfig.BuildConfig.new()
	bad.primary = &"missing_gun"
	bad.weave_layers = _names([&"missing_layer"])
	var errors := session.apply_build(0, bad)
	assert_true(errors.size() >= 2)
	assert_eq(session.config.builds[0].primary, &"rail")
	assert_eq(run.rack.slots[0].upgrade_ids.size(), 0)
	assert_eq(world.controller.weapons.fusion.primary, &"rail")
	var out_of_range := session.apply_build(9, session.config.builds[0])
	assert_true(out_of_range.size() > 0)


func test_apply_does_not_mutate_shared_resources_or_the_parked_slot() -> void:
	var pilot := Pilot.new()
	var fixture := _boot(pilot)
	var world := fixture["world"] as GameWorld
	var run := fixture["run"] as RunState
	var session := fixture["session"] as WeaponLabSession
	assert_true(session.attach(world, run))
	var parked: WeaponBuild = run.rack.slots[1]
	var parked_primary := session.config.builds[1].primary
	var rail := WeaponLibrary.get_weapon(&"rail")
	var rail_damage := rail.damage
	var rail_cooldown := rail.cooldown
	var rail_essence := rail.essence
	var heavy := WeaponLabConfig.registry().get_def(&"heavy_rounds")
	var heavy_effects := heavy.effects.duplicate(true)
	var cfg := WeaponLabConfig.BuildConfig.new()
	cfg.primary = &"rail"
	cfg.absorbed = _names([&"arc"])
	cfg.infused = _names([&"blast"])
	cfg.weave_layers = _names([&"homing"])
	cfg.upgrade_ids = _names([&"heavy_rounds"])
	assert_eq(session.apply_build(0, cfg).size(), 0)
	assert_eq(run.rack.slots[1], parked, "parked slot object is untouched")
	assert_eq(run.rack.slots[1].upgrade_ids.size(), 0)
	assert_eq(run.rack.slots[1].absorbed.size(), 0)
	assert_eq(session.config.builds[1].primary, parked_primary)
	assert_eq(rail.damage, rail_damage)
	assert_eq(rail.cooldown, rail_cooldown)
	assert_eq(rail.essence, rail_essence)
	assert_eq(heavy.effects, heavy_effects)
	assert_eq(heavy.effects.size(), 2)
	# The config owns copies, so mutating the caller's draft cannot leak in.
	cfg.primary = &"arc"
	cfg.absorbed.append(&"shot")
	assert_eq(session.config.builds[0].primary, &"rail")
	assert_eq(session.config.builds[0].absorbed.size(), 1)
	# Applying to the parked slot leaves the active build and live gun alone.
	var active_build: WeaponBuild = run.rack.slots[0]
	var live_primary := world.controller.weapons.fusion.primary
	var bcfg := WeaponLabConfig.BuildConfig.new()
	bcfg.primary = &"arc"
	bcfg.weave_layers = _names([&"freeze"])
	assert_eq(session.apply_build(1, bcfg).size(), 0)
	assert_eq(run.rack.slots[0], active_build)
	assert_eq(world.controller.weapons.fusion.primary, live_primary)
	assert_eq(run.rack.active, 0)


func test_two_visibly_different_primaries_fire_and_swap_through_the_rack() -> void:
	var pilot := Pilot.new()
	var fixture := _boot(pilot)
	var world := fixture["world"] as GameWorld
	var run := fixture["run"] as RunState
	var session := fixture["session"] as WeaponLabSession
	assert_true(session.attach(world, run))
	var target: Entity = session.targets_controller().live_targets()[0]
	assert_not_null(target)
	var hp_before := target.health().hp
	var recorder := Recorder.new()
	var on_fired := Callable(recorder, "on_fired")
	EventBus.player_fired.connect(on_fired)
	pilot.fire = true
	_step(world, 0.8)
	assert_true(recorder.fired.has("rail"), "Rail fires through the real WeaponSystem")
	assert_lt(target.health().hp, hp_before, "Rail damages the real target")
	pilot.fire = false
	_step(world, 0.3)
	recorder.fired.clear()
	# Real Tab path: PlayerController emits weapon_swap_requested on intent.swap.
	pilot.swap = true
	world.step(GameWorld.DT)
	assert_eq(run.rack.active, 1, "swap intent uses the real rack swap")
	assert_eq(world.controller.weapons.fusion.primary, &"arc")
	pilot.fire = true
	var hp_after_swap := target.health().hp
	_step(world, 0.8)
	assert_true(recorder.fired.has("arc"), "Arc fires after the swap")
	assert_lt(target.health().hp, hp_after_swap, "Arc damages the real target")
	EventBus.player_fired.disconnect(on_fired)


func test_fusion_and_weave_selections_survive_swap_without_duplicates() -> void:
	var pilot := Pilot.new()
	var fixture := _boot(pilot)
	var world := fixture["world"] as GameWorld
	var run := fixture["run"] as RunState
	var session := fixture["session"] as WeaponLabSession
	assert_true(session.attach(world, run))
	var a := WeaponLabConfig.BuildConfig.new()
	a.primary = &"rail"
	a.absorbed = _names([&"arc"])
	a.infused = _names([&"blast"])
	a.weave_layers = _names([&"homing", &"burn"])
	a.upgrade_ids = _names([&"heavy_rounds"])
	var b := WeaponLabConfig.BuildConfig.new()
	b.primary = &"arc"
	b.absorbed = _names([&"shot"])
	b.infused = _names([&"split"])
	b.weave_layers = _names([&"freeze"])
	assert_eq(session.apply_build(0, a).size(), 0)
	assert_eq(session.apply_build(1, b).size(), 0)
	world.step(GameWorld.DT)
	var weapons := world.controller.weapons
	assert_eq(weapons.fusion.primary, &"rail")
	assert_eq(weapons.fusion.absorbed, _names([&"arc"]))
	assert_eq(weapons.fusion.infused, _names([&"blast"]))
	assert_true(weapons.weave.stacks_of(&"homing") > 0)
	assert_true(weapons.weave.stacks_of(&"burn") > 0)
	assert_eq(run.rack.slots[0].from_capsules, _names([&"homing", &"burn"]))
	assert_true(session.swap_active())
	world.step(GameWorld.DT)
	weapons = world.controller.weapons
	assert_eq(run.rack.active, 1)
	assert_eq(weapons.fusion.primary, &"arc")
	assert_eq(weapons.fusion.absorbed, _names([&"shot"]))
	assert_eq(weapons.fusion.infused, _names([&"split"]))
	assert_true(weapons.weave.stacks_of(&"freeze") > 0)
	assert_eq(weapons.weave.stacks_of(&"homing"), 0, "A's explicit Weave does not leak into B")
	assert_eq(run.rack.slots[1].from_capsules, _names([&"freeze"]))
	assert_eq(run.rack.slots[1].from_capsules.size(), 1)
	_step(world, 0.6)
	assert_eq(session.config.builds[1].primary, &"arc")
	assert_true(session.swap_active())
	world.step(GameWorld.DT)
	weapons = world.controller.weapons
	assert_eq(run.rack.active, 0)
	assert_eq(weapons.fusion.primary, &"rail")
	assert_eq(weapons.fusion.absorbed, _names([&"arc"]))
	assert_eq(weapons.fusion.infused, _names([&"blast"]))
	assert_true(weapons.weave.stacks_of(&"homing") > 0)
	assert_true(weapons.weave.stacks_of(&"burn") > 0)
	assert_eq(weapons.weave.stacks_of(&"freeze"), 0, "B's explicit Weave does not leak back into A")
	assert_eq(run.rack.slots[0].from_capsules, _names([&"homing", &"burn"]))
	assert_eq(run.rack.slots[0].from_capsules.size(), 2)
	assert_eq(session.config.builds[0].absorbed, _names([&"arc"]))
	assert_eq(session.config.builds[0].infused, _names([&"blast"]))
	assert_eq(session.config.builds[0].weave_layers, _names([&"homing", &"burn"]))


func test_reset_clears_transient_shots_and_keeps_selected_builds() -> void:
	var pilot := Pilot.new()
	var fixture := _boot(pilot)
	var world := fixture["world"] as GameWorld
	var run := fixture["run"] as RunState
	var session := fixture["session"] as WeaponLabSession
	assert_true(session.attach(world, run))
	var cfg := WeaponLabConfig.BuildConfig.new()
	cfg.primary = &"shot"
	cfg.missile = &"missile"
	cfg.weave_layers = _names([&"homing"])
	assert_eq(session.apply_build(0, cfg).size(), 0)
	pilot.fire = true
	_step(world, 0.5)
	assert_gt(world.bullets.count(BulletField.Team.PLAYER), 0, "projectile shots exist before reset")
	assert_gt(world.controller.weapons.missiles.live.size(), 0, "missiles exist before reset")
	assert_gt(world.controller.weapons.weave_sim.live_count, 0, "woven shots exist before reset")
	pilot.fire = false
	assert_true(session.set_scenario(WeaponLabTargets.SCENARIO_REFLECT))
	_step(world, 0.7)
	assert_gt(world.bullets.count(BulletField.Team.ENEMY), 0, "reflect shots exist before reset")
	var build_before := run.rack.slots[0]
	assert_eq(session.config.builds[0].weave_layers, _names([&"homing"]))
	session.reset_arena()
	assert_eq(world.bullets.count(BulletField.Team.PLAYER), 0)
	assert_eq(world.bullets.count(BulletField.Team.ENEMY), 0)
	assert_eq(world.controller.weapons.missiles.live.size(), 0)
	assert_eq(world.controller.weapons.ripples.size(), 0)
	assert_eq(world.controller.weapons.weave_sim.live_count, 0)
	assert_eq(world.controller.weapons.fusion.primary, &"shot")
	assert_eq(run.rack.slots[0], build_before)
	assert_eq(session.config.builds[0].primary, &"shot")
	assert_eq(session.config.builds[0].weave_layers, _names([&"homing"]))
	assert_eq(world.controller.weapons.fusion.primary, &"shot")
	assert_eq(world.ctx.rules.s("shot_weapon"), "shot")
	assert_eq(session.targets_controller().live_count(), 1, "reflect scenario target respawns")
	session.reset_arena()
	session.reset_arena()
	assert_true(session.targets_controller().live_count() <= WeaponLabTargets.MAX_TARGETS)
	assert_eq(world.controller.weapons.fusion.primary, &"shot")


func test_range_ticks_stay_bounded_across_scenarios_and_resets() -> void:
	var pilot := Pilot.new()
	var fixture := _boot(pilot)
	var world := fixture["world"] as GameWorld
	var run := fixture["run"] as RunState
	var session := fixture["session"] as WeaponLabSession
	assert_true(session.attach(world, run))
	pilot.fire = true
	assert_true(session.set_scenario(WeaponLabTargets.SCENARIO_GROUP))
	assert_false(session.set_scenario(&"not_a_scenario"))
	for _i in 900:
		world.step(GameWorld.DT)
		assert_lte(world.ctx.enemies.size(), WeaponLabTargets.MAX_TARGETS)
		assert_lte(world.bullets.count(BulletField.Team.PLAYER), BulletField.PLAYER_CAPACITY)
		assert_lte(world.controller.weapons.weave_sim.live_count, LayerBalance.MAX_PROJECTILES)
	assert_lte(session.targets_controller().live_count() + 0, WeaponLabTargets.MAX_TARGETS)
	pilot.fire = false
	assert_true(session.set_scenario(WeaponLabTargets.SCENARIO_REFLECT))
	for _i in 1200:
		world.step(GameWorld.DT)
		assert_lte(world.ctx.enemies.size(), WeaponLabTargets.MAX_TARGETS)
		assert_lte(world.bullets.count(BulletField.Team.ENEMY), WeaponLabTargets.MAX_INCOMING)
		assert_lte(world.bullets.count(BulletField.Team.PLAYER), BulletField.PLAYER_CAPACITY)
	for _i in 8:
		session.reset_arena()
		world.step(GameWorld.DT)
		assert_lte(world.ctx.enemies.size(), WeaponLabTargets.MAX_TARGETS)
		assert_lte(world.bullets.count(BulletField.Team.ENEMY), WeaponLabTargets.MAX_INCOMING)
	assert_eq(world.lives, 3, "safe mode keeps the ship alive in the range")


func test_safe_mode_lets_incoming_shots_pass_without_killing() -> void:
	var pilot := Pilot.new()
	var fixture := _boot(pilot)
	var world := fixture["world"] as GameWorld
	var run := fixture["run"] as RunState
	var session := fixture["session"] as WeaponLabSession
	assert_true(session.attach(world, run))
	assert_true(session.safe_mode)
	assert_true(session.set_scenario(WeaponLabTargets.SCENARIO_REFLECT))
	_step(world, 5.0)
	assert_true(world.controller.alive)
	assert_eq(world.lives, 3)
	assert_eq(int(world.feel.kit.parry.stats().get("parries", 0)), 0)
	assert_gt(session.targets_controller().incoming_shots, 0)


func test_incoming_shots_can_be_really_parried_through_vulnerable_contact() -> void:
	var pilot := Pilot.new()
	var fixture := _boot(pilot)
	var world := fixture["world"] as GameWorld
	var run := fixture["run"] as RunState
	var session := fixture["session"] as WeaponLabSession
	assert_true(ProjectileClass.can_reflect(WeaponLabTargets.ROUND.interaction))
	assert_true(session.attach(world, run))
	assert_true(session.set_scenario(WeaponLabTargets.SCENARIO_REFLECT))
	var kit := world.feel.kit
	var lives_before := world.lives
	var parried := false
	for _i in 420:
		var pool := world.bullets.pools[BulletField.Team.ENEMY]
		var near := false
		for k in pool.count:
			if pool.pos[k].distance_to(world.player.position) <= 36.0:
				near = true
				break
		if near:
			pilot.parry = true
		world.step(GameWorld.DT)
		if int(kit.parry.stats().get("parries", 0)) > 0:
			parried = true
			break
	assert_true(parried, "a real parry resolves when the pilot presses near a reflectable shot")
	assert_true(bool(kit.last_parry.get("ok", false)))
	assert_true(bool(kit.last_parry.get("reflected", false)))
	assert_eq(int(kit.parry.stats().get("parries", 0)), 1)
	assert_eq(world.lives, lives_before)
	assert_true(world.controller.alive)
	assert_gt(world.bullets.count(BulletField.Team.PLAYER), 0, "the reflect spawns the production return shot")
	assert_eq(int(kit.parry.stats().get("whiffs", 0)), 0)


func test_editor_blocks_live_input_until_closed() -> void:
	var pilot := Pilot.new()
	var fixture := _boot(pilot)
	var world := fixture["world"] as GameWorld
	var run := fixture["run"] as RunState
	var session := fixture["session"] as WeaponLabSession
	assert_true(session.attach(world, run))
	var weapons := world.controller.weapons
	var shots_before := weapons.shots_fired
	var active_before := run.rack.active
	var pos_before := world.player.position
	session.open_editor()
	assert_true(session.editor_open())
	assert_true(session.panel.is_open())
	assert_true(get_tree().paused)
	assert_false(world.running)
	pilot.fire = true
	pilot.swap = true
	pilot.parry = true
	pilot.move = Vector2.RIGHT
	for _i in 24:
		world.step(GameWorld.DT)
	assert_eq(weapons.shots_fired, shots_before, "fire cannot leak while editing")
	assert_eq(run.rack.active, active_before, "swap cannot leak while editing")
	assert_eq(world.player.position, pos_before, "move cannot leak while editing")
	assert_eq(int(world.feel.kit.parry.stats().get("parries", 0)), 0)
	# A gameplay key aimed at the panel only moves focus; it cannot swap or exit.
	var tab_event := InputEventKey.new()
	tab_event.keycode = KEY_TAB
	tab_event.physical_keycode = KEY_TAB
	tab_event.pressed = true
	session.panel._input(tab_event)
	assert_true(session.editor_open())
	assert_eq(run.rack.active, active_before)
	pilot.fire = false
	pilot.swap = false
	pilot.parry = false
	pilot.move = Vector2.ZERO
	session.close_editor()
	assert_false(session.editor_open())
	assert_false(get_tree().paused)
	assert_true(world.running)
	_step(world, 0.1)
	assert_eq(weapons.shots_fired, shots_before)
	assert_eq(run.rack.active, active_before)


func test_editor_closing_keeps_charge_cancelled_and_apply_resumes() -> void:
	var pilot := Pilot.new()
	var fixture := _boot(pilot)
	var world := fixture["world"] as GameWorld
	var run := fixture["run"] as RunState
	var session := fixture["session"] as WeaponLabSession
	assert_true(session.attach(world, run))
	var weapons := world.controller.weapons
	pilot.fire = true
	_step(world, 0.2)
	assert_true(weapons.accent_model.is_charging(), "the held gun has live charge state before editing")
	session.open_editor()
	assert_false(weapons.charge_wiring.model.is_charging(), "opening the editor cancels charge")
	assert_false(weapons.accent_model.is_charging(), "opening the editor drops the accent charge")
	pilot.fire = false
	session.panel.select_edit_slot(0)
	session.panel.current_draft().primary = &"arc"
	session.panel.current_draft().weave_layers = _names([&"freeze"])
	session.panel.apply()
	assert_false(session.editor_open(), "successful Apply closes the editor and resumes play")
	assert_false(get_tree().paused)
	assert_true(world.running)
	assert_eq(world.ctx.rules.s("shot_weapon"), "arc")
	assert_eq(run.rack.slots[0].from_capsules, _names([&"freeze"]))
	_step(world, 0.1)
	assert_eq(weapons.fusion.primary, &"arc")
	assert_eq(session.config.builds[0].primary, &"arc")


func test_active_slot_replacement_notifies_hook_and_clears_transients() -> void:
	var pilot := Pilot.new()
	var fixture := _boot(pilot)
	var world := fixture["world"] as GameWorld
	var run := fixture["run"] as RunState
	var session := fixture["session"] as WeaponLabSession
	var recorder := ReplacementRecorder.new()
	recorder.rack = run.rack
	session.build_replaced_handler = Callable(recorder, "on_replaced")
	assert_true(session.attach(world, run))
	assert_eq(recorder.calls.size(), 0, "initial attach installs fresh lab slots without replacement notices")
	var first := WeaponLabConfig.BuildConfig.new()
	first.primary = &"shot"
	first.missile = &"missile"
	assert_eq(session.apply_build(0, first).size(), 0)
	assert_eq(recorder.calls.size(), 1)
	var previous: WeaponBuild = recorder.calls[0]["previous"]
	var next: WeaponBuild = recorder.calls[0]["next"]
	assert_eq(int(recorder.calls[0]["slot"]), 0)
	assert_true(bool(recorder.calls[0]["slot_is_next"]), "hook runs after the rack slot points at the new build")
	assert_true(previous != next)
	pilot.fire = true
	_step(world, 0.5)
	assert_gt(world.bullets.count(BulletField.Team.PLAYER), 0)
	assert_gt(world.controller.weapons.missiles.live.size(), 0)
	var replaced_before := previous
	var replaced_after_placeholder := next
	# Second active replacement: equal numeric identity revisions are still a
	# distinct build object and must notify the runtime hook (no fake revision).
	var second := first.duplicate_config()
	second.weave_layers = _names([&"freeze"])
	assert_eq(session.apply_build(0, second).size(), 0)
	assert_eq(recorder.calls.size(), 2)
	var prev2: WeaponBuild = recorder.calls[1]["previous"]
	var next2: WeaponBuild = recorder.calls[1]["next"]
	assert_true(prev2 == replaced_after_placeholder, "previous build is the one being replaced")
	assert_true(prev2 != next2)
	assert_eq(prev2.identity_revision, next2.identity_revision, "no fake identity revision bump")
	assert_eq(prev2.archetype_id, next2.archetype_id)
	assert_eq(next2.from_capsules, _names([&"freeze"]))
	assert_eq(run.rack.slots[0], next2)
	assert_true(replaced_before != next2)
	assert_eq(world.bullets.count(BulletField.Team.PLAYER), 0, "active Apply clears transient player shots")
	assert_eq(world.bullets.count(BulletField.Team.ENEMY), 0)
	assert_eq(world.controller.weapons.missiles.live.size(), 0, "active Apply clears live missiles")
	assert_eq(world.controller.weapons.weave_sim.live_count, 0)
	assert_eq(world.controller.weapons.fusion.primary, &"shot")


func test_parked_slot_replacement_notifies_hook_and_keeps_active_gun() -> void:
	var pilot := Pilot.new()
	var fixture := _boot(pilot)
	var world := fixture["world"] as GameWorld
	var run := fixture["run"] as RunState
	var session := fixture["session"] as WeaponLabSession
	assert_true(session.attach(world, run))
	var active_cfg := WeaponLabConfig.BuildConfig.new()
	active_cfg.primary = &"shot"
	active_cfg.missile = &"missile"
	assert_eq(session.apply_build(0, active_cfg).size(), 0)
	pilot.fire = true
	_step(world, 0.4)
	assert_gt(world.bullets.count(BulletField.Team.PLAYER), 0)
	assert_true(world.controller.weapons.accent_model.is_charging())
	var active_build: WeaponBuild = run.rack.slots[0]
	var active_bullets := world.bullets.count(BulletField.Team.PLAYER)
	var recorder := ReplacementRecorder.new()
	recorder.rack = run.rack
	session.build_replaced_handler = Callable(recorder, "on_replaced")
	var parked_before: WeaponBuild = run.rack.slots[1]
	var parked_cfg := WeaponLabConfig.BuildConfig.new()
	parked_cfg.primary = &"arc"
	parked_cfg.weave_layers = _names([&"freeze"])
	assert_eq(session.apply_build(1, parked_cfg).size(), 0)
	assert_eq(recorder.calls.size(), 1)
	assert_eq(int(recorder.calls[0]["slot"]), 1)
	assert_true(bool(recorder.calls[0]["slot_is_next"]))
	var parked_next: WeaponBuild = recorder.calls[0]["next"]
	assert_true(parked_before == recorder.calls[0]["previous"])
	assert_true(parked_before != parked_next)
	assert_eq(parked_before.identity_revision, parked_next.identity_revision)
	assert_eq(run.rack.slots[1], parked_next)
	assert_eq(run.rack.slots[0], active_build, "active build object is untouched by parked replacement")
	assert_eq(world.controller.weapons.fusion.primary, &"shot", "live gun stays active")
	assert_eq(world.bullets.count(BulletField.Team.PLAYER), active_bullets, "parked replacement keeps active transient effects")
	assert_false(world.controller.weapons.accent_model.is_charging(), "parked apply drops live charge state")
	assert_false(world.controller.weapons.charge_wiring.model.is_charging())
	# The panel Apply path on the parked slot closes the editor and resumes play.
	pilot.fire = false
	_step(world, 0.1)
	session.open_editor()
	assert_true(session.editor_open())
	session.panel.select_edit_slot(1)
	session.panel.current_draft().weave_layers = _names([&"freeze", &"burn"])
	session.panel.apply()
	assert_false(session.editor_open(), "parked Apply closes the editor")
	assert_false(get_tree().paused)
	assert_true(world.running)
	assert_eq(recorder.calls.size(), 2)
	assert_eq(int(recorder.calls[1]["slot"]), 1)
	assert_true(run.rack.slots[1] == recorder.calls[1]["next"])
	assert_eq(run.rack.slots[1].from_capsules, _names([&"freeze", &"burn"]))
	assert_eq(run.rack.slots[0], active_build)
	# After swapping, the freshly replaced parked build becomes the live gun.
	run.rack.cooldown = 0.0
	assert_true(session.swap_active())
	world.step(GameWorld.DT)
	assert_eq(run.rack.active, 1)
	assert_eq(world.controller.weapons.fusion.primary, &"arc")
	assert_eq(recorder.calls.size(), 2, "swap is not a build replacement")


func test_wrapped_pilot_without_auto_fire_property_stays_manual() -> void:
	var pilot := Pilot.new()
	var fixture := _boot(pilot)
	var world := fixture["world"] as GameWorld
	var run := fixture["run"] as RunState
	var session := fixture["session"] as WeaponLabSession
	assert_true(session.attach(world, run))
	var wrapped := world.controller.intent_source as Object
	assert_not_null(wrapped)
	assert_eq(wrapped.get("auto_fire"), false, "a Pilot without auto_fire stays manual")
	# With explicit charge stages, manual mode holds fire for a release and
	# never turns held firing into an autofire tier-0 stream.
	world.controller.weapons.set_charge_stages(&"rail", ChargeWiring.DEFAULT_STAGES)
	pilot.fire = true
	pilot.charge = true
	_step(world, 0.3)
	assert_eq(world.controller.weapons.shots_fired, 0, "manual custom pilot does not gain an autofire stream")
	assert_true(world.controller.weapons.charge_wiring.model.is_charging())
	pilot.fire = false
	pilot.charge = false
	world.step(GameWorld.DT)


func test_wrapped_source_with_explicit_auto_fire_property_keeps_it() -> void:
	var pilot := AutoPilot.new()
	var fixture := _boot(pilot)
	var world := fixture["world"] as GameWorld
	var run := fixture["run"] as RunState
	var session := fixture["session"] as WeaponLabSession
	assert_true(session.attach(world, run))
	world.step(GameWorld.DT)
	var wrapped := world.controller.intent_source as Object
	assert_not_null(wrapped)
	assert_eq(wrapped.get("auto_fire"), true, "an explicit source auto_fire property is mirrored")


func test_held_gameplay_input_at_editor_close_is_gated_until_released() -> void:
	InputSetup.ensure_actions()
	var human := HumanIntent.new()
	human.follow_settings = false
	human.auto_fire = false
	var fixture := _boot(human)
	var world := fixture["world"] as GameWorld
	var run := fixture["run"] as RunState
	var session := fixture["session"] as WeaponLabSession
	assert_true(session.attach(world, run))
	var weapons := world.controller.weapons
	var shots_before := weapons.shots_fired
	session.open_editor()
	Input.action_press("weapon_swap")
	Input.action_press("fire")
	Input.action_press("charge")
	session.close_editor()
	# Keys are still physically held: they must not become live gameplay input.
	_step(world, 0.2)
	assert_eq(run.rack.active, 0, "held Tab does not swap while gated")
	assert_eq(weapons.shots_fired, shots_before, "held fire/charge does not shoot while gated")
	assert_false(weapons.accent_model.is_charging())
	assert_false(weapons.charge_wiring.model.is_charging())
	Input.action_release("weapon_swap")
	Input.action_release("fire")
	Input.action_release("charge")
	_step(world, 0.05)
	assert_eq(run.rack.active, 0, "releasing a held swap key does not create a press")
	Input.action_press("weapon_swap")
	world.step(GameWorld.DT)
	assert_eq(run.rack.active, 1, "a fresh Tab press after release swaps normally")
	Input.action_release("weapon_swap")


func test_exit_request_is_explicit_and_detach_restores_world_hooks() -> void:
	var pilot := Pilot.new()
	var fixture := _boot(pilot)
	var world := fixture["world"] as GameWorld
	var run := fixture["run"] as RunState
	var session := fixture["session"] as WeaponLabSession
	var original_hook := world.step_hook
	var original_intent: Variant = world.controller.intent_source
	var practice_before := world._practice
	assert_true(session.attach(world, run))
	watch_signals(session)
	session.open_editor()
	session.panel.request_exit()
	assert_false(session.editor_open())
	assert_signal_emitted(session, "exit_requested")
	assert_false(get_tree().paused)
	session.detach()
	assert_eq(world.controller.intent_source, original_intent)
	assert_eq(world.step_hook, original_hook, "the lab hook is removed on detach")
	assert_eq(world._practice, practice_before)
	assert_true(world.running)
