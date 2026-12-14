extends GutTest
## The player-feel modules are reached from a live GameWorld step, not only
## from their own unit tests.

const LAYOUT := preload("res://data/power_bar/classic.tres")
const SPINNER := preload("res://data/enemies/spinner.tres")
const BIG_BULLET := preload("res://data/bullets/enemy_big.tres")
const BLOOD_TINT := preload("res://data/vfx/tints/blood_flesh.tres")

const DT := GameWorld.DT


class ScriptedIntent:
	extends RefCounted

	var move := Vector2.ZERO
	var fire := false
	var dash := false
	var bomb := false

	func read(_world: WorldContext, _can_activate: bool) -> PlayerIntent:
		var intent := PlayerIntent.make(move, fire, false)
		intent.dash = dash
		intent.bomb = bomb
		dash = false
		bomb = false
		return intent


var _shot_charge := 0.0
var _rail_charge := 0.0
var _gore := 0
var _motion := false
var _tint: VfxTintProfile
var _flash := false
var _toggle := false
var _auto_fire := true
var _access_was_null := false


func before_each() -> void:
	InputSetup.ensure_actions()
	_release_inputs()
	var shot := WeaponLibrary.get_weapon(&"shot")
	var rail := WeaponLibrary.get_weapon(&"rail")
	_shot_charge = shot.charge_time
	_rail_charge = rail.charge_time
	_gore = Settings.instance().gore_intensity
	_motion = Settings.instance().reduced_motion_enabled
	_auto_fire = Settings.instance().auto_fire
	_tint = VfxBus.tint
	_access_was_null = AccessibilityOptions.live == null
	if _access_was_null:
		AccessibilityOptions.live = AccessibilityOptions.new()
	_flash = AccessibilityOptions.live.flash_reduction
	_toggle = AccessibilityOptions.live.hold_to_fire_toggle
	Settings.instance().reduced_motion_enabled = false
	Settings.instance().gore_intensity = 3
	AccessibilityOptions.live.flash_reduction = false
	AccessibilityOptions.live.hold_to_fire_toggle = false


func after_each() -> void:
	_release_inputs()
	WeaponLibrary.get_weapon(&"shot").charge_time = _shot_charge
	WeaponLibrary.get_weapon(&"rail").charge_time = _rail_charge
	Settings.instance().gore_intensity = _gore
	Settings.instance().reduced_motion_enabled = _motion
	Settings.instance().auto_fire = _auto_fire
	VfxBus.tint = _tint
	if _access_was_null:
		AccessibilityOptions.live = null
	elif AccessibilityOptions.live != null:
		AccessibilityOptions.live.flash_reduction = _flash
		AccessibilityOptions.live.hold_to_fire_toggle = _toggle


func _release_inputs() -> void:
	for action in ["fire", "dash", "bomb", "power", "move_left", "move_right", "move_up", "move_down"]:
		if InputMap.has_action(action):
			Input.action_release(action)


func _world(intent: Variant) -> GameWorld:
	var world := GameWorld.new()
	add_child_autofree(world)
	world.set_physics_process(false)
	world.setup_run(LAYOUT, RuleSet.new(), 3, intent)
	var stage := StageDef.new()
	stage.id = &"feel_wire"
	stage.display_name = "Feel"
	stage.duration = 60.0
	stage.scroll_speed = 0.0
	world.begin_sector(stage, world.ctx.rules, SeededRng.new(3), 0)
	return world


func _spawn(world: GameWorld, at: Vector2) -> Entity:
	world._spawn_enemy(SPINNER, at, false, -1, false)
	return world.ctx.enemies[world.ctx.enemies.size() - 1]


func _pin(entity: Entity, velocity: Vector2) -> void:
	var mover := entity.get_component(Mover) as Mover
	var move := MoveDef.new()
	move.kind = MoveDef.Kind.LINEAR
	move.velocity = velocity
	mover.set_move(move)


func _kill(world: GameWorld, entity: Entity) -> void:
	var hb := entity.get_component(Hitbox) as Hitbox
	world._on_damage(hb, 9999.0, entity.global_position)


func test_combo_meter_tracks_kills_from_the_world_and_reaches_the_hud() -> void:
	var world := _world(ScriptedIntent.new())
	var hud := Hud.new()
	add_child_autofree(hud)
	var score_before := world.score.score
	_kill(world, _spawn(world, Vector2(900, 200)))
	assert_eq(world.feel.combo.combo, 1, "a real kill reaches ComboMeter")
	assert_eq(world.score.score - score_before, 960, "combo points are not added to the score")
	assert_eq(hud._combo, 1)
	for _i in 4:
		_kill(world, _spawn(world, Vector2(900, 220)))
	assert_almost_eq(world.feel.combo.multiplier_for(world.feel.combo.combo), 1.5, 0.001)
	assert_eq(hud._combo, 5)
	assert_almost_eq(hud._combo_mult, 1.5, 0.001)
	for _i in 160:
		world.step(DT)
	assert_eq(world.feel.combo.combo, 0, "the streak expires on the fixed clock")
	assert_eq(hud._combo, 0)
	_kill(world, _spawn(world, Vector2(900, 240)))
	world.controller.shield_hp = 1
	world._player_hit(world.player.global_position)
	assert_eq(world.feel.combo.combo, 0, "a shield hit breaks the streak")
	assert_gt(world.hitstop.frozen_ticks, 0, "the shield hit asks the hit-stop block for a freeze")


func test_status_burn_slow_and_shock_come_from_live_weapons() -> void:
	var intent := ScriptedIntent.new()
	var world := _world(intent)
	world.controller.health.invulnerable_time = 30.0
	var burner := _spawn(world, Vector2(520, 360))
	_pin(burner, Vector2.ZERO)
	world.controller.receiver.bar.levels[&"laser"] = 1
	intent.fire = true
	for _i in 12:
		world.step(DT)
	var burn := world.feel.status_for(burner)
	assert_not_null(burn)
	assert_true(burn.is_active(StatusEffects.Kind.BURN), "the laser applies burn through the world")
	var hp_while_firing := burner.health().hp
	intent.fire = false
	world.step(DT)
	assert_true(burn.is_active(StatusEffects.Kind.BURN), "burn keeps ticking after the beam stops")
	assert_almost_eq(burner.health().hp, hp_while_firing - CombatFeel.BURN_DPS * DT, 0.0001, "one fixed step of burn damages the enemy")

	intent = ScriptedIntent.new()
	world = _world(intent)
	world.controller.health.invulnerable_time = 30.0
	world.ctx.rules.values["double_weapon"] = "arc"
	world.controller.receiver.bar.levels[&"double"] = 1
	var lead := _spawn(world, Vector2(420, 360))
	var neighbour := _spawn(world, Vector2(640, 360))
	_pin(lead, Vector2(-100, 0))
	_pin(neighbour, Vector2(-100, 0))
	var neighbour_hp := neighbour.health().hp
	intent.fire = true
	world.step(DT)
	intent.fire = false
	var lost := neighbour_hp - neighbour.health().hp
	assert_almost_eq(lost, 2.4, 0.05, "the shock chain does not add a second hit of damage")
	assert_gt(world.feel.chain_queries, 0, "an arc hit asks StatusEffects for chain targets")
	var shocked := world.feel.status_for(neighbour)
	assert_not_null(shocked)
	assert_true(shocked.is_active(StatusEffects.Kind.SHOCK))
	assert_true(shocked.is_active(StatusEffects.Kind.SLOW))
	assert_lt(float(shocked.tick(0.0)["speed_mult"]), 1.0, "slow is reported without moving the body")

	intent = ScriptedIntent.new()
	intent.move = Vector2.RIGHT
	world = _world(intent)
	world.controller.shield_hp = 2
	world.bullets.spawn(BIG_BULLET, world.player.global_position, Vector2.ZERO, BulletField.Team.ENEMY)
	world.step(DT)
	assert_true(world.feel.player_status.is_active(StatusEffects.Kind.SLOW), "a large enemy bullet slows the ship")
	assert_lt(world.feel.player_speed_mult(), 1.0)


func test_dash_and_bomb_spend_ability_charges_from_the_ship() -> void:
	var intent := ScriptedIntent.new()
	intent.move = Vector2.RIGHT
	var world := _world(intent)
	var hud := Hud.new()
	add_child_autofree(hud)
	world.step(DT)
	var coast := world.player.position.x
	world.player.position = PlayerController.SPAWN_POINT
	intent.dash = true
	world.step(DT)
	var dashed := world.player.position.x
	assert_gt(dashed - PlayerController.SPAWN_POINT.x, (coast - PlayerController.SPAWN_POINT.x) * 2.0)
	assert_eq(world.feel.abilities.charges(CombatFeel.DASH_ID), 0)
	assert_gt(world.controller.health.invulnerable_time, 0.0)
	assert_eq(hud._dash_charges, 0)
	intent.dash = true
	world.step(DT)
	assert_eq(world.feel.abilities.charges(CombatFeel.DASH_ID), 0, "a second dash waits for the cooldown")

	var victim := _spawn(world, Vector2(480, 360))
	_pin(victim, Vector2.ZERO)
	var hp := victim.health().hp
	intent.bomb = true
	world.step(DT)
	assert_lt(victim.health().hp, hp, "the bomb ability uses the world's detonation")
	assert_eq(world.feel.abilities.charges(CombatFeel.BOMB_ID), 1)
	assert_eq(hud._bomb_charges, 1)
	var charges := world.feel.abilities.charges(CombatFeel.BOMB_ID)
	world._on_pickup(PickupField.BOMB_ID, world.player.global_position)
	assert_eq(world.feel.abilities.charges(CombatFeel.BOMB_ID), charges, "a pickup bomb is still instant")


func test_input_buffer_reads_dash_and_the_fire_toggle() -> void:
	var human := HumanIntent.new()
	var world := _world(human)
	Input.action_press("dash")
	world.step(DT)
	assert_true(human.input_buffer.is_held(&"dash") or world.feel.abilities.charges(CombatFeel.DASH_ID) == 0)
	assert_eq(world.feel.abilities.charges(CombatFeel.DASH_ID), 0, "the dash key reaches InputBuffer and the cooldown")
	Input.action_release("dash")

	human = HumanIntent.new()
	human.follow_settings = true
	world = _world(human)
	Settings.instance().auto_fire = false
	AccessibilityOptions.live.hold_to_fire_toggle = true
	Input.action_press("fire")
	world.step(DT)
	assert_true(world.controller.last_intent.fire, "the settings toggle latches fire")
	Input.action_release("fire")
	world.step(DT)
	assert_true(world.controller.last_intent.fire, "releasing the key keeps the toggled fire")
	Input.action_press("fire")
	world.step(DT)
	assert_false(world.controller.last_intent.fire, "the next press drops the toggle")
	AccessibilityOptions.live.hold_to_fire_toggle = false


func test_charge_model_accents_a_normal_gun_without_extra_shots() -> void:
	var intent := ScriptedIntent.new()
	intent.fire = true
	var world := _world(intent)
	var frames := 80
	for _i in frames:
		world.step(DT)
	var expected := 0
	var cooldown := 0.0
	for _i in frames:
		cooldown -= DT
		if cooldown <= 0.0:
			expected += 1
			cooldown = 0.11
	assert_eq(world.controller.weapons.shots_fired, expected, "the accent release does not add a shot")
	assert_gte(world.controller.weapons.accent_releases, 1, "holding fire fills ChargeShotModel")
	assert_gt(int(world.controller.weapons.last_accent_payload.get("tier", -1)), 0)


func test_charge_weapon_still_waits_for_a_full_charge() -> void:
	var rail := WeaponLibrary.get_weapon(&"rail")
	rail.charge_time = 0.5
	var intent := ScriptedIntent.new()
	var world := _world(intent)
	world.ctx.rules.values["laser_weapon"] = "rail"
	world.controller.receiver.bar.levels[&"laser"] = 1
	var victim := _spawn(world, Vector2(700, 360))
	_pin(victim, Vector2.ZERO)
	intent.fire = true
	for _i in 10:
		world.step(DT)
	intent.fire = false
	world.step(DT)
	assert_eq(world.controller.weapons.shots_fired, 0, "an early release still fires nothing")
	assert_false(world.controller.weapons.charge_model.is_charging())
	intent.fire = true
	for _i in 45:
		world.step(DT)
	assert_eq(world.controller.weapons.shots_fired, 0)
	var hp := victim.health().hp
	intent.fire = false
	world.step(DT)
	assert_eq(world.controller.weapons.shots_fired, 1)
	var lost := hp - victim.health().hp
	assert_almost_eq(lost, rail.damage * rail.charge_damage_mult, 0.05, "the shot keeps the weapon's charge multiplier")
	assert_gt(float(world.controller.weapons.last_charge_payload.get("damage_mult", 0.0)), 0.0)


func test_homing_steer_turns_a_live_missile() -> void:
	var intent := ScriptedIntent.new()
	intent.fire = true
	var world := _world(intent)
	world.controller.receiver.bar.levels[&"missile"] = 1
	var target := _spawn(world, Vector2(640, 200))
	_pin(target, Vector2.ZERO)
	world.step(DT)
	var missiles := world.controller.weapons.missiles
	assert_false(missiles.live.is_empty(), "the missile slot launches")
	var missile: MissileSwarm.Missile = missiles.live[0]
	var pos := missile.position
	var vel := missile.velocity
	var desired := vel.normalized()
	for hb in world.ctx.targets_near(pos, HomingSteer.ACQUIRE_RADIUS):
		if hb.global_position.x > pos.x - 40.0:
			desired = (hb.global_position - pos).normalized()
			break
	var speed := minf(missile.weapon.missile_speed, vel.length() + 900.0 * DT)
	var aim: Array[Vector2] = [pos + desired * 100.0]
	var boosted := vel.normalized() * speed
	var expected := HomingSteer.steer(pos, boosted, aim, missile.weapon.missile_turn, DT, speed)
	world.step(DT)
	assert_almost_eq(missile.velocity.x, expected.x, 0.02)
	assert_almost_eq(missile.velocity.y, expected.y, 0.02)
	var aim_angle := (target.global_position - pos).angle()
	assert_lt(absf(angle_difference(missile.velocity.angle(), aim_angle)), absf(angle_difference(vel.angle(), aim_angle)),
		"the missile turns toward the enemy")


func test_camera_shake_uses_juice_curves() -> void:
	var cam := CameraRig.new()
	add_child_autofree(cam)
	cam.add_trauma(1.0)
	cam.advance(DT)
	var sample := JuiceCurves.shake_offset(cam.trauma, cam._time, cam._noise.seed, false)
	var expected := Vector2(cam.max_offset.x * sample.x / JuiceCurves.MAX_SHAKE_AMPLITUDE,
		cam.max_offset.y * sample.y / JuiceCurves.MAX_SHAKE_AMPLITUDE)
	assert_almost_eq(cam.offset.x, expected.x, 0.001)
	assert_almost_eq(cam.offset.y, expected.y, 0.001)


func test_hit_flash_respects_the_photosensitivity_guard() -> void:
	var world := _world(ScriptedIntent.new())
	var enemy := _spawn(world, Vector2(700, 300))
	var sprite := enemy.get_component(SkinnedSprite) as SkinnedSprite
	_kill_chip(world, enemy)
	assert_gt(float(sprite.get_instance_shader_parameter(&"flash")), 0.5)

	AccessibilityOptions.live.flash_reduction = true
	var other := _spawn(world, Vector2(760, 300))
	var other_sprite := other.get_component(SkinnedSprite) as SkinnedSprite
	_kill_chip(world, other)
	assert_lt(float(other_sprite.get_instance_shader_parameter(&"flash")), 0.4)

	var block := PostPulseBlock.new()
	add_child_autofree(block)
	var def := VfxBlockDef.new()
	def.block = &"post_pulse"
	def.params = {"chroma": 0.006, "flash": 0.8, "duration": 0.2}
	block.setup(def, VfxProfile.new())
	watch_signals(EventBus)
	block.start({})
	assert_signal_emitted(EventBus, "post_pulse_requested")
	var args: Array = get_signal_parameters(EventBus, "post_pulse_requested")
	assert_almost_eq(float(args[0]), 0.006, 0.0001, "chroma stays")
	assert_almost_eq(float(args[1]), 0.0, 0.0001, "flash reduction zeros the screen flash")
	Settings.instance().reduced_motion_enabled = true
	world.controller.shield_hp = 1
	world.hitstop.frozen_ticks = 0
	world._player_hit(world.player.global_position)
	assert_eq(world.hitstop.frozen_ticks, 0, "reduced motion skips the shield hit-stop")


func test_blood_milestones_follow_gore_and_stay_quiet_when_gore_is_off() -> void:
	VfxBus.tint = BLOOD_TINT
	var world := _world(ScriptedIntent.new())
	var gore := GoreStats.new()
	gore.name = "GoreStats"
	add_child_autofree(gore)
	var hud := Hud.new()
	add_child_autofree(hud)
	for _i in 3:
		_kill(world, _spawn(world, Vector2(900, 180)))
	world.step(DT)
	assert_has(world.feel.milestones.unlocked(), "First Blood")
	assert_eq(hud._banner, "FIRST BLOOD")
	Settings.instance().gore_intensity = 0
	world.feel.milestones.reset()
	hud._banner = ""
	for _i in 3:
		_kill(world, _spawn(world, Vector2(900, 180)))
	world.step(DT)
	assert_eq(world.feel.milestones.unlocked().size(), 0, "gore off does not announce a milestone")
	assert_ne(hud._banner, "FIRST BLOOD")


func test_graze_tracker_fills_from_a_live_near_miss_and_reaches_the_hud() -> void:
	var world := _world(ScriptedIntent.new())
	world.controller.health.invulnerable_time = 30.0
	var hud := Hud.new()
	add_child_autofree(hud)
	var ship := world.player.global_position
	var score_before := world.score.score
	world.bullets.spawn(BIG_BULLET, ship, Vector2.ZERO, BulletField.Team.ENEMY)
	world.step(DT)
	assert_eq(world.feel.graze.meter(), 0.0, "a bullet on the ship is a hit, not a graze")
	assert_eq(world.score.score - score_before, ScoreKeeper.GRAZE_POINTS, "score graze still counts that bullet")
	score_before = world.score.score
	ship = world.player.global_position
	world.bullets.spawn(BIG_BULLET, ship + Vector2(12, 0), Vector2.ZERO, BulletField.Team.ENEMY)
	world.step(DT)
	var filled := GrazeTracker.GRAZE_FILL - GrazeTracker.DRAIN_PER_S * DT
	assert_almost_eq(world.feel.graze.meter(), filled, 0.0001, "the near miss fills GrazeTracker")
	assert_almost_eq(hud._graze_meter, filled, 0.0001)
	assert_eq(world.score.score - score_before, ScoreKeeper.GRAZE_POINTS)
	world.step(DT)
	assert_almost_eq(world.feel.graze.meter(), filled - GrazeTracker.DRAIN_PER_S * DT, 0.0001,
		"the same bullet does not graze twice")
	ship = world.player.global_position
	for _i in 10:
		world.bullets.spawn(BIG_BULLET, ship + Vector2(12, 0), Vector2.ZERO, BulletField.Team.ENEMY)
	world.step(DT)
	assert_eq(hud._banner, "GRAZE", "a full meter reaches the HUD")
	assert_eq(world.feel.graze.meter(), 0.0, "a full meter spends")


func _kill_chip(world: GameWorld, entity: Entity) -> void:
	var hb := entity.get_component(Hitbox) as Hitbox
	world._on_damage(hb, 1.0, entity.global_position)
