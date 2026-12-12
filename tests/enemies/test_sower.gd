extends GutTest
## ENM-13: the Sower crosses on a gentle sine and drops slow seeds behind it
## that brake to a near-stop and linger as floating hazards. Data only: the
## .tres files drive every value.

const SOWER: EnemyDef = preload("res://data/enemies/sower.tres")
const SEEDS: PatternDef = preload("res://data/patterns/sower_seeds.tres")
const DT := 1.0 / 60.0

var _combat: CombatSpace
var _field: BulletField
var _world: WorldContext


func before_each() -> void:
	_combat = CombatSpace.new()
	_field = BulletField.new()
	_field.setup(_combat)
	_world = WorldContext.new()
	_world.bullets = _field
	_world.player_pos = Vector2(200, 360)


func after_each() -> void:
	_field.dispose()
	_field.free()
	_combat.dispose()


func _sower(at: Vector2 = Vector2(1100, 300)) -> Entity:
	var e := EnemyFactory.build(SOWER, at)
	add_child_autofree(e)
	return e


func _drop_one_seed(at: Vector2) -> Entity:
	var e := _sower(at)
	var ticks := int(ceil((SOWER.fire_delay + 0.3) / DT))
	for i in ticks:
		e.tick(DT, _world)
	return e


func test_sower_loads_and_builds() -> void:
	assert_eq(SOWER.id, &"sower")
	assert_eq(SOWER.display_name, "Sower")
	assert_false(SOWER.sprite_key.is_empty(), "the sower names a sprite key")
	assert_almost_eq(SOWER.hp, 3.0, 0.001, "three darts' worth of hp")
	assert_false(SOWER.patterns.is_empty(), "the sower carries a seed pattern")
	assert_eq(SOWER.patterns[0], SEEDS)
	assert_almost_eq(SOWER.fire_interval, 0.6, 0.001, "it drops about every 0.6 s")
	assert_gt(SOWER.points, 100, "it is worth a good score")
	assert_not_null(SOWER.move, "the sower has a move recipe")
	assert_eq(SOWER.move.kind, MoveDef.Kind.SINE, "it weaves gently")
	assert_lt(SOWER.move.velocity.x, -180.0, "it crosses the screen fairly fast")

	var e := _sower()
	assert_eq(e.def, SOWER)
	assert_eq(e.entity_id, &"sower")
	assert_eq(e.team, Entity.Team.ENEMY)
	assert_eq(e.points, 250)

	var health := e.get_component(Health) as Health
	assert_not_null(health, "the sower has health")
	assert_almost_eq(health.max_hp, 3.0, 0.001)
	var hitbox := e.get_component(Hitbox) as Hitbox
	assert_not_null(hitbox, "the sower has a hitbox")
	assert_almost_eq(hitbox.radius, SOWER.hitbox_radius, 0.001)
	assert_not_null(e.get_component(Mover), "the sower moves")
	assert_not_null(e.get_component(Emitter), "the sower drops seeds")


func test_sower_leaves_lingering_seeds() -> void:
	var e := _drop_one_seed(Vector2(900, 300))
	assert_eq(_field.count(BulletField.Team.ENEMY), 1, "the sower drops one seed")

	var pool := _field.pools[BulletField.Team.ENEMY]
	assert_gt(pool.pos[0].x, e.position.x, "the seed is left behind, to its right")

	for i in int(round(3.2 / DT)):
		_field.step(DT)
	assert_eq(_field.count(BulletField.Team.ENEMY), 1, "the seed lingers as a hazard")

	assert_almost_eq(SEEDS.bullet.lifetime, 3.5, 0.05, "seeds linger about 3.5 s")
	for i in 60:
		_field.step(DT)
	assert_eq(_field.count(BulletField.Team.ENEMY), 0, "the seed eventually expires")


func test_sower_seeds_are_slow() -> void:
	assert_eq(SEEDS.id, &"sower_seeds")
	assert_eq(SEEDS.shape, PatternDef.Shape.SINGLE)
	assert_eq(SEEDS.count, 1, "one seed per drop")
	assert_false(SEEDS.aimed, "seeds are not aimed")
	assert_almost_eq(SEEDS.angle_deg, 0.0, 0.001, "seeds fire backward, to the right")
	assert_lt(SEEDS.speed, 100.0, "seeds leave slowly")

	var seed := SEEDS.bullet
	assert_not_null(seed, "the pattern names its seed")
	assert_lt(seed.accel, 0.0, "the seed brakes")
	assert_gt(seed.min_speed, 0.0, "it keeps drifting")
	assert_lt(seed.min_speed, 30.0, "braking brings it nearly to a stop")

	_drop_one_seed(Vector2(900, 300))
	var pool := _field.pools[BulletField.Team.ENEMY]
	var start_speed := pool.vel[0].length()
	assert_gt(pool.vel[0].x, 0.0, "the seed drifts right, behind the sower")
	assert_lt(start_speed, 100.0, "it starts slowly")

	for i in 120:
		_field.step(DT)
	var later_speed := pool.vel[0].length()
	assert_lt(later_speed, start_speed, "the seed decelerates")
	assert_almost_eq(later_speed, seed.min_speed, 0.5, "it settles at the min speed")
	assert_gt(later_speed, 0.0, "it never fully stops")
