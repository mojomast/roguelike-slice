extends GutTest

const LAYOUT := preload("res://data/power_bar/classic.tres")
const DEFAULT_STAGES: ChargeStageDef = preload("res://data/charge/default_stages.tres")
const DT := GameWorld.DT
const EPSILON := 0.0001


class ScriptedIntent:
	extends RefCounted

	var move := Vector2.ZERO
	var fire := false
	var charge := false
	var auto_fire := true

	func read(_world: WorldContext, _can_activate: bool) -> PlayerIntent:
		var intent := PlayerIntent.make(move, fire, false)
		intent.charge = charge
		return intent


func _world(intent: Variant) -> GameWorld:
	var world := GameWorld.new()
	add_child_autofree(world)
	world.set_physics_process(false)
	world.setup_run(LAYOUT, RuleSet.new(), 3, intent)
	var stage := StageDef.new()
	stage.id = &"charge_wiring"
	stage.display_name = "Charge wiring"
	stage.duration = 60.0
	stage.scroll_speed = 0.0
	world.begin_sector(stage, world.ctx.rules, SeededRng.new(3), 0)
	return world


func _steps(world: GameWorld, count: int) -> void:
	for _i in count:
		world.step(DT)


func _stages(world: GameWorld) -> void:
	world.controller.weapons.set_charge_stages(&"shot", DEFAULT_STAGES)


func test_auto_fire_keeps_tier0_stream_and_dedicated_charge_releases_stages() -> void:
	var intent := ScriptedIntent.new()
	intent.fire = true
	var world := _world(intent)
	_stages(world)
	var weapons := world.controller.weapons
	_steps(world, 8)
	var stream_shots := weapons.shots_fired
	assert_gt(stream_shots, 0)
	assert_eq(weapons.staged_releases, 0)
	intent.charge = true
	_steps(world, 15)
	assert_eq(weapons.charge_wiring.model.current_stage(), 1)
	assert_gt(weapons.shots_fired, stream_shots, "the ordinary stream continues during dedicated charge")
	stream_shots = weapons.shots_fired
	intent.charge = false
	world.step(DT)
	assert_eq(int(weapons.last_staged_payload.get("stage", -1)), 1)
	assert_eq(weapons.staged_releases, 1)
	assert_gt(weapons.shots_fired, stream_shots)
	assert_eq(weapons.charge_wiring.model.release_count, 1)
	stream_shots = weapons.shots_fired
	_steps(world, 10)
	assert_gt(weapons.shots_fired, stream_shots, "release does not suppress later tier-0 fire")


func test_manual_fire_hold_release_uses_one_staged_model() -> void:
	var intent := ScriptedIntent.new()
	intent.auto_fire = false
	intent.fire = true
	intent.charge = true
	var world := _world(intent)
	_stages(world)
	var weapons := world.controller.weapons
	_steps(world, 42)
	assert_eq(weapons.shots_fired, 0, "ordinary cooldown shots wait for manual release")
	assert_eq(weapons.charge_wiring.model.current_stage(), 2)
	assert_eq(weapons.staged_releases, 0, "dedicated charge does not create a second model or release")
	intent.fire = false
	intent.charge = false
	world.step(DT)
	assert_eq(int(weapons.last_staged_payload.get("stage", -1)), 2)
	assert_eq(weapons.charge_wiring.model.release_count, 1)
	assert_eq(weapons.shots_fired, 1)
	assert_eq(world.bullets.count(BulletField.Team.PLAYER), 3)
	assert_eq(world.feel.kit.staged_heat_calls, 1, "the staged weapon spends its heat cost once")
	intent.charge = true
	_steps(world, 20)
	assert_false(weapons.charge_wiring.model.is_charging(), "dedicated charge is ignored in manual mode")
	assert_eq(weapons.shots_fired, 1)
	intent.charge = false
	intent.fire = true
	world.step(DT)
	intent.fire = false
	world.step(DT)
	assert_eq(int(weapons.last_staged_payload.get("stage", -1)), 0, "a manual tap emits tier zero")
	assert_eq(weapons.charge_wiring.model.release_count, 2)
	assert_eq(weapons.shots_fired, 2)


func test_swap_typing_modal_pause_cancel_without_release_or_heat() -> void:
	for reason: StringName in [&"swap", &"typing", &"modal", &"pause"]:
		var intent := ScriptedIntent.new()
		intent.auto_fire = false
		intent.fire = true
		var world := _world(intent)
		_stages(world)
		var weapons := world.controller.weapons
		var rack := WeaponRack.new()
		weapons.bind_rack(rack)
		var events: Array[Dictionary] = []
		weapons.charge_wiring.charge_cancelled.connect(func(event: Dictionary) -> void: events.append(event))
		_steps(world, 15)
		var releases := weapons.charge_wiring.model.release_count
		var heat := world.feel.kit.heat.heat()
		if reason == &"swap":
			assert_true(rack.commit_swap(weapons.fusion, ""))
			assert_eq(rack.active, 1)
		else:
			world.feel.kit.cancel_charge(reason)
		assert_eq(weapons.last_charge_cancel.get("reason"), reason)
		assert_true(bool(weapons.last_charge_cancel.get("cancelled", false)))
		assert_eq(weapons.charge_wiring.model.release_count, releases, String(reason))
		assert_eq(weapons.shots_fired, 0, String(reason))
		assert_almost_eq(world.feel.kit.heat.heat(), heat, EPSILON, String(reason))
		assert_eq(events.size(), 1, String(reason))
		intent.fire = false
		world.step(DT)
		assert_eq(weapons.charge_wiring.model.release_count, releases, "cancel cannot become a later release")
		assert_eq(weapons.shots_fired, 0)
		assert_almost_eq(world.feel.kit.heat.heat(), heat, EPSILON)
		world.free()


func test_combat_kit_volley_maps_to_stage_two_and_spends_heat_once() -> void:
	var intent := ScriptedIntent.new()
	intent.charge = true
	var world := _world(intent)
	_steps(world, 42)
	var kit := world.feel.kit
	assert_eq(int(kit.last_charge_payload.get("stage", -1)), 2)
	assert_eq(kit.charge_shots, 1)
	assert_eq(kit.charge_bullets, CombatKit.CHARGE_SHOTS)
	assert_eq(world.bullets.count(BulletField.Team.PLAYER), CombatKit.CHARGE_SHOTS)
	var pool := world.bullets.pools[BulletField.Team.PLAYER] as BulletPool
	for i in CombatKit.CHARGE_SHOTS:
		assert_almost_eq(pool.vel[i].length(), CombatKit.SHOT_SPEED, EPSILON)
		assert_almost_eq(pool.vel[i].angle(), (float(i) - 1.0) * CombatKit.CHARGE_SPREAD, EPSILON)
	assert_eq(kit.charge_heat_calls, CombatKit.CHARGE_SHOTS, "only the legacy per-projectile heat adapter spends")
	assert_eq(kit.staged_heat_calls, 0, "the returned stage heat is not spent a second time")
	assert_almost_eq(kit.heat.heat(), 0.3 - HeatGauge.DEFAULT_COOL_PER_S * DT, EPSILON)
	var held := kit.charge_bullets
	_steps(world, 30)
	assert_eq(kit.charge_bullets, held, "holding after completion does not repeat the volley")


func test_autopilot_keeps_the_legacy_path_and_never_charges() -> void:
	var world := _world(Autopilot.new())
	_stages(world)
	var weapons := world.controller.weapons
	_steps(world, 30)
	assert_gt(weapons.shots_fired, 0)
	assert_eq(weapons.charge_wiring.model.held_time(), 0.0)
	assert_eq(weapons.charge_wiring.model.release_count, 0)
	assert_eq(world.feel.kit.charge_bullets, 0)
	var before := weapons.shots_fired
	var origins: Array[Vector2] = [world.player.position + Vector2(26, 0)]
	for _i in 45:
		weapons.update(DT, world.ctx, true, origins, world.controller.receiver.bar, [], true, true, true)
	assert_gt(weapons.shots_fired, before, "even a forced dedicated input leaves the legacy tier-0 path active")
	assert_eq(weapons.charge_wiring.model.held_time(), 0.0)
	assert_eq(weapons.charge_wiring.model.release_count, 0)
	assert_eq(weapons.staged_releases, 0)
