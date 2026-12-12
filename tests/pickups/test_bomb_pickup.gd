extends GutTest
## PICK-2: a bomb pickup spawns with its own art key, cancels every enemy
## bullet on collection, and chips every enemy on screen through the normal
## damage path.

const LAYOUT := preload("res://data/power_bar/classic.tres")
const ROUND := preload("res://data/bullets/enemy_round.tres")
const SHOT := preload("res://data/bullets/player_shot.tres")
const CARRIER: EnemyDef = preload("res://data/enemies/carrier.tres")
const CORE_WARDEN: BossDef = preload("res://data/bosses/core_warden.tres")


func _world() -> GameWorld:
	var world: GameWorld = add_child_autofree(GameWorld.new()) as GameWorld
	world.set_physics_process(false)
	var rules := RuleSet.new()
	world.setup_run(LAYOUT, rules, 3, Autopilot.new())
	world.ctx.rules = rules
	return world


func _deploy(world: GameWorld, def: Resource, at: Vector2) -> Entity:
	var e := EnemyFactory.build(def as EnemyDef, at)
	world.enemies_root.add_child(e)
	for node in e.get_components(Hitbox):
		(node as Hitbox).attach(world.combat)
	world.ctx.enemies.append(e)
	return e


func _deploy_boss(world: GameWorld, at: Vector2) -> Entity:
	var e := BossFactory.build(CORE_WARDEN)
	e.position = at
	world.enemies_root.add_child(e)
	for node in e.get_components(Hitbox):
		(node as Hitbox).attach(world.combat)
	world.ctx.enemies.append(e)
	world.boss = e
	return e


func _collect_bomb(world: GameWorld) -> void:
	world.pickups.spawn(&"bomb", world.ctx.player_pos)
	world.pickups.tick(GameWorld.DT, world.ctx)


func test_bomb_pickup_spawns_with_its_key() -> void:
	var field: PickupField = add_child_autofree(PickupField.new())
	var c := field.spawn(&"bomb", Vector2(400, 300)) as SkinnedSprite
	assert_not_null(c)
	assert_eq(c.get_meta("pickup_id"), &"bomb", "the capsule carries the bomb id")
	assert_eq(c.asset_key, "pickup_bomb", "bombs use their own art key")
	assert_eq(c.tint, PickupField.BOMB_TINT, "a red-orange placeholder tint until art lands")


func test_bomb_clears_enemy_bullets() -> void:
	var world := _world()
	for i in 3:
		assert_true(world.bullets.spawn(ROUND, Vector2(500 + i * 10, 300), Vector2.ZERO,
			BulletField.Team.ENEMY))
	assert_true(world.bullets.spawn(SHOT, Vector2(300, 300), Vector2.ZERO,
		BulletField.Team.PLAYER))
	var before := world.score.score
	_collect_bomb(world)
	assert_eq(world.bullets.count(BulletField.Team.ENEMY), 0, "every enemy bullet is cancelled")
	assert_eq(world.bullets.count(BulletField.Team.PLAYER), 1, "player shots are untouched")
	assert_eq(world.stats.cancels, 3, "cancels are counted like other cancels")
	assert_eq(world.score.score, before + 30, "cancels pay the usual cancel points")


func test_bomb_damages_enemies_on_screen() -> void:
	var world := _world()
	var near := _deploy(world, CARRIER, Vector2(900, 300))
	var far := _deploy(world, CARRIER, Vector2(1500, 300))
	var boss := _deploy_boss(world, Vector2(1040, 360))
	var near_full := near.health().hp
	var far_full := far.health().hp
	var boss_full := boss.health().hp
	_collect_bomb(world)
	assert_almost_eq(near.health().hp, near_full - 6.0, 0.001, "on-screen enemies take 6")
	assert_almost_eq(boss.health().hp, boss_full - 6.0, 0.001, "the boss takes 6 too")
	assert_almost_eq(far.health().hp, far_full, 0.001, "off-screen enemies are not hit")
