extends GutTest

const LAYOUT := preload("res://data/power_bar/classic.tres")
const SPINNER := preload("res://data/enemies/spinner.tres")
const DT := GameWorld.DT


class QuietIntent:
	extends RefCounted

	func read(_world: WorldContext, _can_activate: bool) -> PlayerIntent:
		return PlayerIntent.make(Vector2.ZERO, false, false)


func _world() -> GameWorld:
	var world := GameWorld.new()
	add_child_autofree(world)
	world.set_physics_process(false)
	world.setup_run(LAYOUT, RuleSet.new(), 3, QuietIntent.new())
	var stage := StageDef.new()
	stage.id = &"burn_damage"
	stage.display_name = "Burn Damage"
	stage.duration = 60.0
	stage.scroll_speed = 0.0
	world.begin_sector(stage, world.ctx.rules, SeededRng.new(3), 0)
	return world


func _spawn(world: GameWorld) -> Entity:
	world._spawn_enemy(SPINNER, Vector2(900, 200), false, -1, false)
	var enemy := world.ctx.enemies[world.ctx.enemies.size() - 1] as Entity
	var mover := enemy.get_component(Mover) as Mover
	var move := MoveDef.new()
	move.kind = MoveDef.Kind.LINEAR
	move.velocity = Vector2.ZERO
	mover.set_move(move)
	return enemy


func test_burn_damages_an_enemy_over_time() -> void:
	var world := _world()
	var enemy := _spawn(world)
	var health := enemy.get_component(Health) as Health
	assert_not_null(health)
	var starting_hp := health.hp
	world.feel.note_weapon_hit(enemy, &"beam", 0.0)
	for _i in 6:
		world.step(DT)
	assert_almost_eq(starting_hp - health.hp, CombatFeel.BURN_DPS * DT * 6.0, 0.0001)
	assert_true(world.feel.status_for(enemy).is_active(StatusEffects.Kind.BURN))

	watch_signals(EventBus)
	health.hp = CombatFeel.BURN_DPS * DT * 0.5
	var kills := int(world.stats.kills)
	world.step(DT)
	assert_true(enemy.dead, "a lethal burn tick uses the normal enemy kill route")
	assert_eq(int(world.stats.kills), kills + 1)
	assert_signal_emit_count(EventBus, "enemy_destroyed", 1)
	world.step(DT)
	assert_eq(int(world.stats.kills), kills + 1, "the same burn death is not scored twice")
	assert_signal_emit_count(EventBus, "enemy_destroyed", 1)


func test_burn_stops_when_it_expires() -> void:
	var world := _world()
	var enemy := _spawn(world)
	var health := enemy.get_component(Health) as Health
	var starting_hp := health.hp
	world.feel.note_weapon_hit(enemy, &"beam", 0.0)
	for _i in 61:
		world.step(DT)
	var burn := world.feel.status_for(enemy)
	assert_not_null(burn)
	assert_false(burn.is_active(StatusEffects.Kind.BURN))
	assert_almost_eq(starting_hp - health.hp, CombatFeel.BURN_DPS * CombatFeel.BURN_DURATION_S, 0.0001)
	var expired_hp := health.hp
	for _i in 10:
		world.step(DT)
	assert_eq(health.hp, expired_hp, "an expired burn deals no further damage")


func test_player_burn_never_damages_the_ship() -> void:
	var world := _world()
	var health := world.controller.health
	var starting_hp := health.hp
	world.feel.player_status.apply(StatusEffects.Kind.BURN, CombatFeel.BURN_DPS, CombatFeel.BURN_DURATION_S)
	for _i in 61:
		world.step(DT)
	assert_eq(health.hp, starting_hp)
	assert_false(world.feel.player_status.is_active(StatusEffects.Kind.BURN))
