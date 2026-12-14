extends GutTest
## The combat rule modules run inside a live GameWorld step: bombs and
## cancels clear bullets and play bursts, parry rewards a timed press,
## hold releases a charge volley, lock-on shoots a marked enemy, and the
## heat gauge refuses fire once a volley overheats it.

const LAYOUT := preload("res://data/power_bar/classic.tres")
const SPINNER := preload("res://data/enemies/spinner.tres")
const ROUND := preload("res://data/bullets/enemy_round.tres")

const DT := GameWorld.DT


class ScriptedIntent:
	extends RefCounted

	var move := Vector2.ZERO
	var fire := false
	var bomb := false
	var parry := false
	var lock_on := false
	var charge := false

	func read(_world: WorldContext, _can_activate: bool) -> PlayerIntent:
		var intent := PlayerIntent.make(move, fire, false)
		intent.bomb = bomb
		intent.parry = parry
		intent.lock_on = lock_on
		intent.charge = charge
		bomb = false
		parry = false
		return intent


func before_each() -> void:
	InputSetup.ensure_actions()
	_release_inputs()


func after_each() -> void:
	_release_inputs()


func _release_inputs() -> void:
	for action in ["fire", "dash", "bomb", "power", "parry", "lock_on", "charge",
			"move_left", "move_right", "move_up", "move_down"]:
		if InputMap.has_action(action):
			Input.action_release(action)


func _world(intent: Variant) -> GameWorld:
	var world := GameWorld.new()
	add_child_autofree(world)
	world.set_physics_process(false)
	world.setup_run(LAYOUT, RuleSet.new(), 3, intent)
	var stage := StageDef.new()
	stage.id = &"combat_kit"
	stage.display_name = "Combat"
	stage.duration = 60.0
	stage.scroll_speed = 0.0
	world.begin_sector(stage, world.ctx.rules, SeededRng.new(3), 0)
	return world


func _spawn(world: GameWorld, at: Vector2) -> Entity:
	world._spawn_enemy(SPINNER, at, false, -1, false)
	return world.ctx.enemies[world.ctx.enemies.size() - 1]


func _pin(entity: Entity) -> void:
	var mover := entity.get_component(Mover) as Mover
	var move := MoveDef.new()
	move.kind = MoveDef.Kind.LINEAR
	move.velocity = Vector2.ZERO
	mover.set_move(move)


func _has_key(action: String, key: Key) -> bool:
	for ev in InputMap.action_get_events(action):
		if ev is InputEventKey and (ev as InputEventKey).physical_keycode == key:
			return true
	return false


func _has_button(action: String, button: JoyButton) -> bool:
	for ev in InputMap.action_get_events(action):
		if ev is InputEventJoypadButton and (ev as InputEventJoypadButton).button_index == button:
			return true
	return false


func _has_axis(action: String, axis: JoyAxis) -> bool:
	for ev in InputMap.action_get_events(action):
		if ev is InputEventJoypadMotion and (ev as InputEventJoypadMotion).axis == axis:
			return true
	return false


func test_new_actions_keep_existing_bindings() -> void:
	var fire_events := InputMap.action_get_events("fire").size()
	var bomb_events := InputMap.action_get_events("bomb").size()
	InputSetup.ensure_actions()
	assert_eq(InputMap.action_get_events("fire").size(), fire_events, "fire bindings are not rewritten")
	assert_eq(InputMap.action_get_events("bomb").size(), bomb_events, "bomb bindings are not rewritten")
	assert_true(_has_key("fire", KEY_Z))
	assert_true(_has_key("fire", KEY_SPACE))
	assert_true(_has_button("fire", JOY_BUTTON_A))
	assert_true(_has_key("bomb", KEY_V))
	assert_true(_has_button("bomb", JOY_BUTTON_X))
	assert_true(_has_key("dash", KEY_C))
	assert_true(_has_button("dash", JOY_BUTTON_LEFT_SHOULDER))
	assert_true(_has_key("parry", KEY_Q))
	assert_true(_has_button("parry", JOY_BUTTON_RIGHT_STICK))
	assert_true(_has_key("lock_on", KEY_E))
	assert_true(_has_axis("lock_on", JOY_AXIS_TRIGGER_RIGHT))
	assert_true(_has_key("charge", KEY_F))
	assert_true(_has_axis("charge", JOY_AXIS_TRIGGER_LEFT))
	assert_false(_has_key("parry", KEY_Z), "parry does not take the fire key")
	assert_false(_has_key("charge", KEY_V), "charge does not take the bomb key")


func test_bomb_clears_bullets_with_cancel_vfx_and_iframes() -> void:
	var intent := ScriptedIntent.new()
	var world := _world(intent)
	for i in 4:
		world.bullets.spawn(ROUND, Vector2(400 + i * 30, 200), Vector2.ZERO, BulletField.Team.ENEMY)
	var victim := _spawn(world, Vector2(480, 360))
	_pin(victim)
	var hp := victim.health().hp
	var before := world.score.score
	intent.bomb = true
	world.step(DT)
	assert_eq(world.bullets.count(BulletField.Team.ENEMY), 0, "the bomb clears enemy bullets")
	assert_eq(world.feel.kit.cancel_vfx, 4, "each sampled cancel plays a burst")
	assert_eq(int(world.feel.kit.last_cancel.get("cancelled", 0)), 4)
	assert_eq(world.stats.cancels, 4)
	assert_eq(world.score.score, before + 40, "cancel points stay on the existing score path")
	assert_lt(victim.health().hp, hp, "bomb damage still goes through the hit path")
	assert_gt(world.controller.health.invulnerable_time, 1.0, "BombRules grants the iframe window")
	assert_eq(world.feel.abilities.charges(CombatFeel.BOMB_ID), 1)
	intent.bomb = true
	world.step(DT)
	assert_eq(world.feel.abilities.charges(CombatFeel.BOMB_ID), 1, "a second bomb waits out the active window")


func test_parry_inside_window_cancels_and_scores() -> void:
	var intent := ScriptedIntent.new()
	var world := _world(intent)
	world.bullets.spawn(ROUND, world.player.global_position, Vector2.ZERO, BulletField.Team.ENEMY)
	var before := world.score.score
	intent.parry = true
	world.step(DT)
	var stats: Dictionary = world.feel.kit.parry.stats()
	assert_eq(int(stats.get("parries", 0)), 1)
	assert_eq(int(stats.get("perfects", 0)), 1, "the same-step resolve is a perfect parry")
	assert_eq(world.bullets.count(BulletField.Team.ENEMY), 0)
	assert_gt(world.feel.kit.cancel_vfx, 0, "the cancelled bullet plays a burst")
	assert_eq(int(world.feel.kit.last_cancel.get("points", 0)), int(BulletCancelRules.REASON_VALUES["parry"]))
	assert_gte(world.score.score, before + int(BulletCancelRules.REASON_VALUES["parry"]))
	assert_eq(world.lives, 3, "the parried bullet does not hit the ship")


func test_parry_reflects_a_laser_kind() -> void:
	var intent := ScriptedIntent.new()
	var world := _world(intent)
	var laser := ROUND.duplicate() as BulletDef
	laser.id = &"laser"
	world.bullets.spawn(laser, world.player.global_position, Vector2.LEFT * 40.0, BulletField.Team.ENEMY)
	intent.parry = true
	world.step(DT)
	assert_true(bool(world.feel.kit.last_parry.get("reflected", false)))
	assert_eq(world.bullets.count(BulletField.Team.ENEMY), 0)
	assert_eq(world.bullets.count(BulletField.Team.PLAYER), 1, "a reflected laser comes back as a shot")
	assert_eq(String(ROUND.id), "enemy_round", "the shared bullet def is unchanged")


func test_parry_outside_window_whiffs() -> void:
	var intent := ScriptedIntent.new()
	var world := _world(intent)
	intent.parry = true
	world.step(DT)
	for _i in 20:
		world.step(DT)
	world.bullets.spawn(ROUND, world.player.global_position, Vector2.ZERO, BulletField.Team.ENEMY)
	var lives := world.lives
	world.step(DT)
	var stats: Dictionary = world.feel.kit.parry.stats()
	assert_gte(int(stats.get("whiffs", 0)), 1)
	assert_eq(int(stats.get("parries", 0)), 0)
	assert_lt(world.lives, lives, "a late bullet is not parried")


func test_hold_releases_one_charge_volley() -> void:
	var intent := ScriptedIntent.new()
	var world := _world(intent)
	intent.charge = true
	var steps := 0
	while world.feel.kit.charge_bullets < CombatKit.CHARGE_SHOTS and steps < 80:
		world.step(DT)
		steps += 1
	assert_eq(world.feel.kit.charge_shots, 1, "the hold completes once")
	assert_eq(world.feel.kit.charge_bullets, CombatKit.CHARGE_SHOTS, "the volley is the charge shot")
	var held := world.feel.kit.charge_bullets
	for _i in 30:
		world.step(DT)
	assert_eq(world.feel.kit.charge_bullets, held, "holding through the cooldown does not repeat")


func test_lock_on_shots_reach_the_marked_enemy() -> void:
	var intent := ScriptedIntent.new()
	var world := _world(intent)
	var enemy := _spawn(world, Vector2(400, 360))
	_pin(enemy)
	var hp := enemy.health().hp
	intent.lock_on = true
	for _i in 10:
		world.step(DT)
	assert_gt(world.feel.kit.lock.locked().size(), 0, "dwell time inside the reticle buys a lock")
	intent.lock_on = false
	world.step(DT)
	assert_gt(world.feel.kit.lock_shots, 0, "release fires one shot per lock")
	var hit := false
	for _i in 25:
		world.step(DT)
		if enemy.health().hp < hp:
			hit = true
			break
	assert_true(hit, "the lock shot travels to the enemy it marked")


func test_heat_gauge_refuses_fire_until_it_cools() -> void:
	var intent := ScriptedIntent.new()
	var world := _world(intent)
	world.feel.kit.heat.heat_per_shot = 1.0
	intent.charge = true
	var steps := 0
	while world.feel.kit.charge_shots < 1 and steps < 80:
		world.step(DT)
		steps += 1
	assert_eq(world.feel.kit.charge_bullets, 1, "the shot that fills the gauge still leaves the barrel")
	assert_true(world.feel.kit.heat.is_overheated(world.ctx.time))
	intent.fire = true
	var fired := world.controller.weapons.shots_fired
	for _i in 8:
		world.step(DT)
	assert_eq(world.controller.weapons.shots_fired, fired, "overheat locks the primary gun")
	for _i in 110:
		world.step(DT)
	assert_gt(world.controller.weapons.shots_fired, fired, "the gun resumes once the gauge has cooled")


func test_auto_bomb_saves_a_lethal_hit() -> void:
	var intent := ScriptedIntent.new()
	var world := _world(intent)
	world.controller.shield_hp = 0
	world.feel.kit.bombs.set_auto_bomb(true)
	world.bullets.spawn(ROUND, Vector2(900, 120), Vector2.ZERO, BulletField.Team.ENEMY)
	world.bullets.spawn(ROUND, world.player.global_position, Vector2.ZERO, BulletField.Team.ENEMY)
	world.step(DT)
	assert_eq(world.lives, 3, "the auto bomb spends stock instead of a life")
	assert_eq(world.feel.kit.bombs.stock(), 0)
	assert_eq(world.bullets.count(BulletField.Team.ENEMY), 0, "the save still clears the field")
	assert_gt(world.feel.kit.cancel_vfx, 0)
	assert_gt(world.controller.health.invulnerable_time, 1.0)


func test_parry_key_arms_the_window() -> void:
	var world := _world(HumanIntent.new())
	Input.action_press("parry")
	world.step(DT)
	Input.action_release("parry")
	assert_false(world.feel.kit.parry.can_press(world.ctx.time), "the parry key arms the timing window")
	assert_eq(int(world.feel.kit.parry.stats().get("parries", 0)), 0)
