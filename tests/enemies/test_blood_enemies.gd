extends GutTest
## ENM-18: three data-only blood enemies for level 3. A Leech weaves in a
## tight sine with a slow lane drift, a Clotter holds then bursts into a slow
## ten-bullet ring, and a Vein Crawler walks the floor and spits short aimed
## two-bullet bursts. None of them is wired into a stage.

const LEECH: EnemyDef = preload("res://data/enemies/leech.tres")
const CLOTTER: EnemyDef = preload("res://data/enemies/clotter.tres")
const CRAWLER: EnemyDef = preload("res://data/enemies/vein_crawler.tres")
const DART: EnemyDef = preload("res://data/enemies/dart.tres")
const CLOTTER_BURST: PatternDef = preload("res://data/patterns/clotter_burst.tres")
const CRAWLER_SPIT: PatternDef = preload("res://data/patterns/crawler_spit.tres")
const DT := 1.0 / 60.0
const FLOOR_Y := 640.0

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


func _leech(at: Vector2 = Vector2(1000, 280)) -> Entity:
	var e := EnemyFactory.build(LEECH, at)
	add_child_autofree(e)
	return e


func _clotter(at: Vector2 = Vector2(1100, 360)) -> Entity:
	var e := EnemyFactory.build(CLOTTER, at)
	add_child_autofree(e)
	return e


func _crawler(at: Vector2 = Vector2(900, 300)) -> Entity:
	var e := EnemyFactory.build(CRAWLER, at)
	add_child_autofree(e)
	return e


func _angle(pool: BulletPool, slot: int) -> float:
	return fposmod(rad_to_deg(pool.vel[slot].angle()), 360.0)


func test_blood_enemies_load_and_build() -> void:
	assert_eq(LEECH.id, &"leech")
	assert_eq(CLOTTER.id, &"clotter")
	assert_eq(CRAWLER.id, &"vein_crawler")
	for def: EnemyDef in [LEECH, CLOTTER, CRAWLER]:
		assert_false(def.display_name.is_empty(), "%s names itself" % def.id)
		assert_false(def.sprite_key.is_empty(), "%s names a sprite key" % def.id)
		assert_gt(def.points, 0, "%s scores" % def.id)

	assert_almost_eq(LEECH.hp, 1.5 * DART.hp, 0.001, "the leech has about 1.5 darts' hp")
	assert_almost_eq(CLOTTER.hp, 3.0 * DART.hp, 0.001, "the clotter has about 3 darts' hp")
	assert_almost_eq(CRAWLER.hp, 2.5 * DART.hp, 0.001, "the crawler has about 2.5 darts' hp")

	assert_true(LEECH.patterns.is_empty(), "the leech carries no bullets")
	assert_null(LEECH.death_pattern, "the leech does not burst on death")
	assert_eq(LEECH.move.kind, MoveDef.Kind.SINE, "the leech slithers")

	assert_eq(CLOTTER.patterns, [CLOTTER_BURST], "the clotter carries the burst")
	assert_eq(CLOTTER.move.kind, MoveDef.Kind.STOP_AND_GO, "the clotter holds in place")
	assert_gt(CLOTTER.move.hold_time, 0.0, "it holds before bursting")

	assert_eq(CRAWLER.patterns, [CRAWLER_SPIT], "the crawler carries the spit")
	assert_not_null(CRAWLER.scene, "the crawler is a bespoke ground scene")

	var leech := _leech()
	var clotter := _clotter()
	var crawler := _crawler()
	for e: Entity in [leech, clotter, crawler]:
		assert_eq(e.team, Entity.Team.ENEMY)
		assert_not_null(e.health(), "%s has health" % e.entity_id)
		assert_not_null(e.get_component(Hitbox), "%s has a hitbox" % e.entity_id)
		assert_not_null(e.get_component(Mover), "%s moves" % e.entity_id)
		assert_not_null(e.get_component(SkinnedSprite), "%s draws a sprite" % e.entity_id)
	assert_null(leech.get_component(Emitter), "a bulletless leech has no emitter")
	assert_not_null(clotter.get_component(Emitter), "the clotter fires its burst")
	assert_not_null(crawler.get_component(Emitter), "the crawler fires its spit")

	assert_eq(leech.entity_id, &"leech")
	assert_eq(clotter.entity_id, &"clotter")
	assert_eq(crawler.entity_id, &"vein_crawler")
	assert_almost_eq(leech.health().max_hp, LEECH.hp, 0.001)
	assert_almost_eq(clotter.health().max_hp, CLOTTER.hp, 0.001)
	assert_almost_eq(crawler.health().max_hp, CRAWLER.hp, 0.001)


func test_leech_drifts_toward_the_player() -> void:
	assert_lt(LEECH.move.amplitude, 24.0, "the weave is tight")
	assert_gt(LEECH.move.frequency, 2.0, "the weave is quick")
	assert_gt(LEECH.move.velocity.y, 0.0, "the lane drift carries it toward the player below")

	var leech := _leech()
	var start := leech.position
	_world.player_pos = Vector2(200, 520)
	var start_gap := absf(start.y - _world.player_pos.y)
	assert_eq(_field.count(BulletField.Team.ENEMY), 0)

	# Two seconds is six whole 3 Hz cycles, so the weave returns to its baseline.
	for i in 120:
		leech.tick(DT, _world)

	assert_lt(leech.position.x, start.x, "the leech slithers left")
	assert_almost_eq(leech.position.x, start.x + LEECH.move.velocity.x * 120.0 * DT, 1.0,
		"it keeps its data speed")
	assert_gt(leech.position.y, start.y, "it drifts down toward a player below")
	assert_lt(absf(leech.position.y - _world.player_pos.y), start_gap,
		"the drift closes the gap to the player's lane")
	assert_almost_eq(leech.position.y - start.y,
		LEECH.move.velocity.y * 120.0 * DT, 1.0,
		"six full cycles leave only the baseline drift")
	assert_eq(_field.count(BulletField.Team.ENEMY), 0, "a leech never fires")


func test_clotter_bursts_into_a_ring() -> void:
	assert_eq(CLOTTER_BURST.id, &"clotter_burst")
	assert_eq(CLOTTER_BURST.shape, PatternDef.Shape.RING, "the burst is a full ring")
	assert_eq(CLOTTER_BURST.count, 10, "ten bullets cover the ring")
	assert_lt(CLOTTER_BURST.speed, 140.0, "the ring is slow")
	assert_not_null(CLOTTER_BURST.bullet, "the burst names its bullet")

	var clotter := _clotter()
	var emitter := clotter.get_component(Emitter) as Emitter
	assert_not_null(emitter, "the clotter has an Emitter")
	assert_almost_eq(emitter.interval, CLOTTER.fire_interval, 0.001)

	for i in int(ceil((CLOTTER.fire_delay + 1.0) / DT)):
		clotter.tick(DT, _world)
		if emitter.shots_fired > 0:
			break
	assert_eq(emitter.shots_fired, 1, "the clotter bursts once after its delay")
	assert_almost_eq(clotter.position.x, CLOTTER.move.stop_x, 1.0,
		"it is parked at its hold point when it bursts")
	assert_eq(_field.count(BulletField.Team.ENEMY), CLOTTER_BURST.count,
		"the burst is a ten-bullet ring")

	var pool := _field.pools[BulletField.Team.ENEMY]
	var base := _angle(pool, 0)
	for i in CLOTTER_BURST.count:
		assert_almost_eq(pool.vel[i].length(), CLOTTER_BURST.speed, 1.0,
			"ring bullet %d keeps its speed" % i)
		assert_almost_eq(fposmod(_angle(pool, i) - base, 360.0),
			360.0 * i / CLOTTER_BURST.count, 0.5,
			"ring bullet %d keeps its even spacing" % i)


func test_vein_crawler_walks_and_spits() -> void:
	assert_eq(CRAWLER_SPIT.id, &"crawler_spit")
	assert_eq(CRAWLER_SPIT.shape, PatternDef.Shape.FAN, "the spit is a narrow fan")
	assert_eq(CRAWLER_SPIT.count, 2, "two bullets per spit")
	assert_true(CRAWLER_SPIT.aimed, "each spit aims at the player")
	assert_eq(CRAWLER_SPIT.bursts, 1, "the spit is a short single burst")
	assert_lt(CRAWLER_SPIT.speed, 300.0, "the spit is a readable speed")

	var crawler := _crawler()
	var feet := crawler.get_component(GroundWalker) as GroundWalker
	var emitter := crawler.get_component(Emitter) as Emitter
	var sprite := crawler.get_component(SkinnedSprite) as SkinnedSprite
	assert_not_null(feet, "the crawler carries a GroundWalker")
	assert_not_null(emitter, "the crawler carries an Emitter")
	assert_not_null(sprite, "the crawler carries a sprite")

	crawler.tick(DT, _world)
	assert_almost_eq(crawler.position.y, FLOOR_Y, 0.01, "it snaps to the floor")
	assert_eq(feet.facing, -1, "it walks toward a player on the left")
	assert_true(sprite.flip_h, "its art faces left")
	var start_x := crawler.position.x
	for i in 30:
		crawler.tick(DT, _world)
	assert_lt(crawler.position.x, start_x, "it walks toward the player")
	assert_almost_eq(crawler.position.y, FLOOR_Y, 0.01, "it hugs the floor while walking")

	for i in int(ceil((CRAWLER.fire_delay + 1.0) / DT)):
		crawler.tick(DT, _world)
		if emitter.shots_fired > 0:
			break
	assert_eq(emitter.shots_fired, 1, "the crawler spits after its delay")
	assert_eq(_field.count(BulletField.Team.ENEMY), CRAWLER_SPIT.count,
		"one spit is a two-bullet burst")

	var pool := _field.pools[BulletField.Team.ENEMY]
	var to_player := (_world.player_pos - crawler.position).normalized()
	for i in CRAWLER_SPIT.count:
		assert_almost_eq(pool.vel[i].length(), CRAWLER_SPIT.speed, 1.0,
			"spit bullet %d keeps its speed" % i)
		assert_gt(pool.vel[i].normalized().dot(to_player), 0.98,
			"spit bullet %d heads at the player" % i)
