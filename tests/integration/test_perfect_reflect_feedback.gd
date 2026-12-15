extends GutTest
## Perfect parries of shipped reflectable rounds feed ReflectChain and emit
## feedback on the existing signals; normal parries keep their old rewards.

const LAYOUT := preload("res://data/power_bar/classic.tres")
const ROUND := preload("res://data/bullets/enemy_round.tres")
const PLAYER_SHOT := preload("res://data/bullets/player_shot.tres")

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
	stage.id = &"perfect_reflect"
	stage.display_name = "Perfect Reflect"
	stage.duration = 60.0
	stage.scroll_speed = 0.0
	world.begin_sector(stage, world.ctx.rules, SeededRng.new(3), 0)
	return world


func _spawn_round(world: GameWorld) -> void:
	world.bullets.spawn(ROUND, world.player.global_position + Vector2(40.0, 0.0), Vector2.LEFT * 40.0, BulletField.Team.ENEMY)


func _player_shot_damages(world: GameWorld) -> Array[float]:
	var out: Array[float] = []
	var pool := world.bullets.pools[BulletField.Team.PLAYER]
	for i in pool.count:
		out.append(world.bullets.get_def(int(pool.def_index[i])).damage)
	return out


func test_perfect_parry_of_shipped_round_extends_chain_and_emits_feedback() -> void:
	var intent := ScriptedIntent.new()
	var world := _world(intent)
	watch_signals(EventBus)
	_spawn_round(world)
	var before := world.score.score
	intent.parry = true
	world.step(DT)
	var first: Dictionary = world.feel.kit.last_reflect
	assert_eq(int(first.get("chain", 0)), 1, "a perfect reflect starts the chain")
	assert_almost_eq(float(first.get("multiplier", 0.0)), 1.0, 0.0001)
	assert_almost_eq(float(first.get("damage_mult", 0.0)), ReflectChain.PERFECT_DAMAGE_MULT, 0.0001)
	assert_eq(int(first.get("hitstop_frames", 0)), ReflectChain.PERFECT_HITSTOP_FRAMES)
	assert_eq(int(first.get("energy", 0)), ReflectChain.PERFECT_ENERGY)
	assert_almost_eq(float(first.get("charge_accel_s", 0.0)), ReflectChain.PERFECT_CHARGE_ACCEL_S, 0.0001)
	assert_eq(int(first.get("bonus_score", 0)), ReflectChain.PERFECT_BONUS_SCORE)
	assert_eq(world.score.score,
			before + int(BulletCancelRules.REASON_VALUES["parry"]) + ReflectChain.PERFECT_BONUS_SCORE,
			"base parry score plus the perfect bonus lands on the score path")
	assert_signal_emitted_with_parameters(EventBus, "hitstop_requested", [ReflectChain.PERFECT_HITSTOP_FRAMES])
	assert_signal_emitted(EventBus, "score_changed")
	assert_eq(world.bullets.count(BulletField.Team.ENEMY), 0, "the reflected round is consumed")
	assert_eq(world.bullets.count(BulletField.Team.PLAYER), 1, "the round returns as a player shot")
	assert_almost_eq(_player_shot_damages(world)[0], PLAYER_SHOT.damage * ReflectChain.PERFECT_DAMAGE_MULT,
			0.0001, "the return shot carries the perfect damage multiplier")
	for _i in ReflectChain.PERFECT_HITSTOP_FRAMES:
		world.step(DT)
	assert_eq(world.hitstop.frozen_ticks, 0, "the perfect hit-stop plays out")
	var second_before := world.score.score
	_spawn_round(world)
	intent.parry = true
	world.step(DT)
	var second: Dictionary = world.feel.kit.last_reflect
	assert_eq(int(second.get("chain", 0)), 2, "a second perfect reflect extends the chain")
	assert_almost_eq(float(second.get("multiplier", 0.0)), 1.25, 0.0001)
	assert_eq(int(second.get("bonus_score", 0)),
			int(round(float(ReflectChain.PERFECT_BONUS_SCORE) * 1.25)))
	assert_eq(world.score.score,
			second_before + int(BulletCancelRules.REASON_VALUES["parry"]) + int(second.get("bonus_score", 0)),
			"the chained bonus scales with the bounded multiplier")


func test_normal_parry_rewards_are_unchanged() -> void:
	var intent := ScriptedIntent.new()
	var world := _world(intent)
	watch_signals(EventBus)
	intent.parry = true
	world.step(DT)
	for _i in 5:
		world.step(DT)
	_spawn_round(world)
	var before := world.score.score
	world.step(DT)
	assert_true(bool(world.feel.kit.last_parry.get("reflected", false)), "the shipped round reflects")
	assert_false(bool(world.feel.kit.last_parry.get("perfect", false)), "the parry is outside the perfect window")
	var payload: Dictionary = world.feel.kit.last_reflect
	assert_eq(int(payload.get("chain", 0)), 1)
	assert_almost_eq(float(payload.get("damage_mult", 0.0)), ReflectChain.NORMAL_DAMAGE_MULT, 0.0001)
	assert_eq(int(payload.get("hitstop_frames", 0)), 0)
	assert_eq(int(payload.get("energy", 0)), 0)
	assert_almost_eq(float(payload.get("charge_accel_s", 0.0)), 0.0, 0.0001)
	assert_eq(int(payload.get("bonus_score", 0)), 0)
	var base := int(BulletCancelRules.REASON_VALUES["parry"])
	assert_eq(int(world.feel.kit.last_cancel.get("points", 0)), base, "the base parry reward is untouched")
	assert_eq(world.score.score, before + base, "normal parry pays only the existing base reward")
	assert_eq(world.hitstop.frozen_ticks, 0, "normal parry requests no hit-stop")
	assert_eq(_player_shot_damages(world)[0], PLAYER_SHOT.damage, "the normal return shot keeps base damage")
	assert_eq(world.bullets.count(BulletField.Team.PLAYER), 1)
