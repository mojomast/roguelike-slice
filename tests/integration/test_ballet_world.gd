extends GutTest

const ROUND := preload("res://data/bullets/enemy_round.tres")

class Pilot:
	var intent := PlayerIntent.new()
	func read(_ctx: WorldContext, _buy: bool) -> PlayerIntent:
		return intent


func _world(pilot: Pilot) -> GameWorld:
	var world := GameWorld.new()
	add_child_autofree(world)
	world.set_physics_process(false)
	var rules := RuleSet.new()
	world.setup_run(preload("res://data/power_bar/classic.tres"), rules, 3, pilot)
	var stage := StageDef.new()
	stage.duration = 60.0
	world.begin_sector(stage, rules, SeededRng.new(7), 0)
	world.controller.health.invulnerable_time = 0.0
	return world


func test_input_intercepts_before_damage_and_pays_once() -> void:
	var pilot := Pilot.new()
	var world := _world(pilot)
	world.overdrive.credit(100)
	pilot.intent.overdrive = true
	world.bullets.spawn(ROUND, world.player.position + Vector2(35, 0), Vector2.LEFT, BulletField.Team.ENEMY)
	world.step(GameWorld.DT)
	assert_eq(world.overdrive.active_ticks, 239)
	assert_eq(world.bullets.count(BulletField.Team.PLAYER), 1)
	assert_eq(world.stats.cancels, 1)
	assert_eq(world.score.score, ScoreKeeper.CANCEL_POINTS)


func test_unreflectable_fatal_hit_resets_drive_and_reports_velocity() -> void:
	var world := _world(Pilot.new())
	world.overdrive.credit(100)
	world.overdrive.activate(&"arc")
	var spike := ROUND.duplicate() as BulletDef
	spike.interaction = ProjectileClass.Kind.UNREFLECTABLE
	var at := world.player.position
	world.bullets.spawn(spike, at, Vector2.LEFT, BulletField.Team.ENEMY)
	watch_signals(EventBus)
	world._resolve_player_hits()
	assert_signal_emitted_with_parameters(EventBus, "death_spotlight", [at, Vector2.LEFT, spike.id])
	assert_eq(world.overdrive.active_ticks, 0)
	assert_eq(world.lives, 2)
