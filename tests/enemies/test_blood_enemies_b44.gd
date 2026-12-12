extends GutTest
## ENM-26: two more data-only blood enemies. An Eosinophil weaves in with a
## gentle sine and sprays a five-bullet granule fan; a Basophil drifts slowly
## straight left as a tough, high-value medal carrier. Neither is wired into
## a stage.

const EOSINOPHIL: EnemyDef = preload("res://data/enemies/eosinophil.tres")
const BASOPHIL: EnemyDef = preload("res://data/enemies/basophil.tres")
const DART: EnemyDef = preload("res://data/enemies/dart.tres")
const GRANULES: PatternDef = preload("res://data/patterns/eosinophil_granules.tres")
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


func _eosinophil(at: Vector2 = Vector2(1000, 280)) -> Entity:
	var e := EnemyFactory.build(EOSINOPHIL, at)
	add_child_autofree(e)
	return e


func _basophil(at: Vector2 = Vector2(1100, 360)) -> Entity:
	var e := EnemyFactory.build(BASOPHIL, at)
	add_child_autofree(e)
	return e


func _angle(pool: BulletPool, slot: int) -> float:
	return fposmod(rad_to_deg(pool.vel[slot].angle()), 360.0)


func test_b44_blood_enemies_load_and_build() -> void:
	assert_eq(EOSINOPHIL.id, &"eosinophil")
	assert_eq(BASOPHIL.id, &"basophil")
	for def: EnemyDef in [EOSINOPHIL, BASOPHIL]:
		assert_false(def.display_name.is_empty(), "%s names itself" % def.id)
		assert_false(def.sprite_key.is_empty(), "%s names a sprite key" % def.id)
		assert_gt(def.points, 0, "%s scores" % def.id)

	assert_almost_eq(EOSINOPHIL.hp, 1.6 * DART.hp, 0.001, "the eosinophil has about 1.6 darts' hp")
	assert_almost_eq(BASOPHIL.hp, 3.0 * DART.hp, 0.001, "the basophil has about 3 darts' hp")

	assert_eq(EOSINOPHIL.patterns, [GRANULES], "the eosinophil carries its granule fan")
	assert_eq(EOSINOPHIL.move.kind, MoveDef.Kind.SINE, "the eosinophil weaves")
	assert_true(BASOPHIL.patterns.is_empty(), "the basophil carries no bullets")
	assert_null(BASOPHIL.death_pattern, "the basophil does not burst on death")
	assert_eq(BASOPHIL.move.kind, MoveDef.Kind.LINEAR, "the basophil drifts straight")
	assert_not_null(BASOPHIL.drop, "the basophil drops something")
	assert_gt(BASOPHIL.drop.medal_chance, 0.0, "the basophil carries a medal")

	var eosinophil := _eosinophil()
	var basophil := _basophil()
	for e: Entity in [eosinophil, basophil]:
		assert_eq(e.team, Entity.Team.ENEMY)
		assert_not_null(e.health(), "%s has health" % e.entity_id)
		assert_not_null(e.get_component(Hitbox), "%s has a hitbox" % e.entity_id)
		assert_not_null(e.get_component(Mover), "%s moves" % e.entity_id)
		assert_not_null(e.get_component(SkinnedSprite), "%s draws a sprite" % e.entity_id)
	assert_not_null(eosinophil.get_component(Emitter), "the eosinophil fires its fan")
	assert_null(basophil.get_component(Emitter), "a bulletless basophil has no emitter")
	assert_not_null(basophil.get_component(DropOnDeath), "the basophil drops its medal")

	assert_eq(eosinophil.entity_id, &"eosinophil")
	assert_eq(basophil.entity_id, &"basophil")
	assert_almost_eq(eosinophil.health().max_hp, EOSINOPHIL.hp, 0.001)
	assert_almost_eq(basophil.health().max_hp, BASOPHIL.hp, 0.001)


func test_eosinophil_sprays_a_granule_fan() -> void:
	assert_eq(GRANULES.id, &"eosinophil_granules")
	assert_eq(GRANULES.shape, PatternDef.Shape.FAN, "the granules form a fan")
	assert_eq(GRANULES.count, 5, "five granules per spray")
	assert_not_null(GRANULES.bullet, "the granule fan names its bullet")
	assert_almost_eq(GRANULES.spread_deg, 50.0, 0.001, "the fan is a readable spread")

	var eosinophil := _eosinophil()
	var emitter := eosinophil.get_component(Emitter) as Emitter
	assert_not_null(emitter, "the eosinophil has an Emitter")
	assert_almost_eq(emitter.interval, EOSINOPHIL.fire_interval, 0.001)
	assert_almost_eq(EOSINOPHIL.fire_interval, 2.4, 0.001, "it sprays about every 2.4 s")

	for i in int(ceil((EOSINOPHIL.fire_delay + 1.0) / DT)):
		eosinophil.tick(DT, _world)
		if emitter.shots_fired > 0:
			break
	assert_eq(emitter.shots_fired, 1, "the eosinophil sprays once after its delay")
	assert_eq(_field.count(BulletField.Team.ENEMY), GRANULES.count,
		"one spray is a five-bullet fan")

	var pool := _field.pools[BulletField.Team.ENEMY]
	var base := _angle(pool, 0)
	for i in GRANULES.count:
		assert_almost_eq(pool.vel[i].length(), GRANULES.speed, 1.0,
			"granule %d keeps its speed" % i)
		assert_almost_eq(fposmod(_angle(pool, i) - base, 360.0),
			GRANULES.spread_deg * i / (GRANULES.count - 1), 0.5,
			"granule %d keeps its even spacing" % i)
		assert_gt(pool.vel[i].normalized().dot(Vector2.LEFT), 0.85,
			"granule %d sprays ahead to the left" % i)


func test_basophil_is_a_slow_tough_drifter() -> void:
	assert_lt(BASOPHIL.move.velocity.x, 0.0, "the basophil drifts left")
	assert_gt(BASOPHIL.move.velocity.x, -160.0, "the basophil drifts slowly")
	assert_gt(BASOPHIL.move.velocity.x, EOSINOPHIL.move.velocity.x,
		"the basophil is slower than the weaving eosinophil")
	assert_true(BASOPHIL.points >= 250, "the basophil is worth a decent score")
	assert_gt(BASOPHIL.points, DART.points, "it scores more than a dart")

	var basophil := _basophil()
	var start := basophil.position
	for i in 60:
		basophil.tick(DT, _world)
	assert_almost_eq(basophil.position.x, start.x + BASOPHIL.move.velocity.x * 60.0 * DT, 1.0,
		"it keeps its data speed")
	assert_almost_eq(basophil.position.y, start.y, 0.001, "it drifts straight, not weaving")
	assert_eq(_field.count(BulletField.Team.ENEMY), 0, "a basophil never fires")
