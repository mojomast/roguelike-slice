extends GutTest
## ENM-L4C: three data-only toon enemies for level 4. A Jelly Blob wobbles
## left in a slow sine and lobs one slow aimed round, a Crayon Sprinter races
## left and curves toward the player's lane without firing, and a Stamp Press
## parks and stamps a five-bullet fan. None of them is wired into a stage.

const JELLY: EnemyDef = preload("res://data/enemies/jelly_blob.tres")
const SPRINTER: EnemyDef = preload("res://data/enemies/crayon_sprinter.tres")
const STAMP: EnemyDef = preload("res://data/enemies/stamp_press.tres")
const DART: EnemyDef = preload("res://data/enemies/dart.tres")
const JELLY_SHOT: PatternDef = preload("res://data/patterns/jelly_blob_shot.tres")
const SPRINTER_SHOT: PatternDef = preload("res://data/patterns/crayon_sprinter_shot.tres")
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


func _build(def: EnemyDef, at: Vector2) -> Entity:
	var e := EnemyFactory.build(def, at)
	add_child_autofree(e)
	return e


func _angle(pool: BulletPool, slot: int) -> float:
	return fposmod(rad_to_deg(pool.vel[slot].angle()), 360.0)


func test_level4_c_enemies_load_and_build() -> void:
	assert_eq(JELLY.id, &"jelly_blob")
	assert_eq(SPRINTER.id, &"crayon_sprinter")
	assert_eq(STAMP.id, &"stamp_press")
	for def: EnemyDef in [JELLY, SPRINTER, STAMP]:
		assert_false(def.display_name.is_empty(), "%s names itself" % def.id)
		assert_false(def.sprite_key.is_empty(), "%s names a sprite key" % def.id)
		assert_gt(def.points, 0, "%s scores" % def.id)

	assert_almost_eq(JELLY.hp, 1.6 * DART.hp, 0.001, "the jelly blob has about 1.6 darts' hp")
	assert_almost_eq(SPRINTER.hp, 1.2 * DART.hp, 0.001, "the sprinter has about 1.2 darts' hp")
	assert_almost_eq(STAMP.hp, 3.0 * DART.hp, 0.001, "the stamp press has about 3 darts' hp")

	assert_eq(JELLY.patterns, [JELLY_SHOT], "the jelly blob carries its lobbed shot")
	assert_eq(JELLY.move.kind, MoveDef.Kind.SINE, "the jelly blob wobbles")
	assert_true(SPRINTER.patterns.is_empty(), "the sprinter carries no bullets")
	assert_eq(SPRINTER.move.kind, MoveDef.Kind.HOMING_Y, "the sprinter curves toward the player")
	assert_eq(STAMP.patterns, [SPRINTER_SHOT], "the stamp press carries the fan")
	assert_eq(STAMP.move.kind, MoveDef.Kind.STOP_AND_GO, "the stamp press parks")

	var jelly := _build(JELLY, Vector2(1000, 280))
	var sprinter := _build(SPRINTER, Vector2(1100, 320))
	var stamp := _build(STAMP, Vector2(900, 360))
	for e: Entity in [jelly, sprinter, stamp]:
		assert_eq(e.team, Entity.Team.ENEMY)
		assert_not_null(e.health(), "%s has health" % e.entity_id)
		assert_not_null(e.get_component(Hitbox), "%s has a hitbox" % e.entity_id)
		assert_not_null(e.get_component(Mover), "%s moves" % e.entity_id)
		assert_not_null(e.get_component(SkinnedSprite), "%s draws a sprite" % e.entity_id)
	assert_not_null(jelly.get_component(Emitter), "the jelly blob fires")
	assert_null(sprinter.get_component(Emitter), "the sprinter never fires")
	assert_not_null(stamp.get_component(Emitter), "the stamp press fires")

	assert_eq(jelly.entity_id, &"jelly_blob")
	assert_eq(sprinter.entity_id, &"crayon_sprinter")
	assert_eq(stamp.entity_id, &"stamp_press")
	assert_almost_eq(jelly.health().max_hp, JELLY.hp, 0.001)
	assert_almost_eq(sprinter.health().max_hp, SPRINTER.hp, 0.001)
	assert_almost_eq(stamp.health().max_hp, STAMP.hp, 0.001)


func test_jelly_blob_is_defined() -> void:
	assert_eq(JELLY_SHOT.id, &"jelly_blob_shot")
	assert_eq(JELLY_SHOT.shape, PatternDef.Shape.SINGLE, "the blob lobs one round")
	assert_eq(JELLY_SHOT.count, 1, "one bullet per volley")
	assert_true(JELLY_SHOT.aimed, "the blob aims at the player")
	assert_lt(JELLY_SHOT.speed, 240.0, "the lob is slow")
	assert_not_null(JELLY_SHOT.bullet, "the shot names its bullet")
	assert_almost_eq(JELLY.fire_interval, 2.2, 0.001, "it fires about every 2.2 seconds")
	assert_gt(JELLY.move.amplitude, 20.0, "the wobble is visible")
	assert_lt(JELLY.move.velocity.x, 0.0, "it drifts left")

	var blob := _build(JELLY, Vector2(1000, 280))
	var emitter := blob.get_component(Emitter) as Emitter
	assert_not_null(emitter, "the blob has an Emitter")
	assert_almost_eq(emitter.interval, JELLY.fire_interval, 0.001)
	var start := blob.position
	for i in int(ceil((JELLY.fire_delay + 0.2) / DT)):
		blob.tick(DT, _world)
		if emitter.shots_fired > 0:
			break
	assert_gt(emitter.shots_fired, 0, "the blob lobs after its delay")
	assert_eq(_field.count(BulletField.Team.ENEMY), JELLY_SHOT.count,
		"one volley is a single round")
	assert_lt(blob.position.x, start.x, "it keeps drifting left while it fires")

	var pool := _field.pools[BulletField.Team.ENEMY]
	var to_player := (_world.player_pos - blob.position).normalized()
	assert_almost_eq(pool.vel[0].length(), JELLY_SHOT.speed, 1.0, "the lob keeps its speed")
	assert_gt(pool.vel[0].normalized().dot(to_player), 0.98, "the lob heads at the player")


func test_stamp_press_is_defined() -> void:
	assert_eq(SPRINTER_SHOT.id, &"crayon_sprinter_shot")
	assert_eq(SPRINTER_SHOT.shape, PatternDef.Shape.FAN, "the stamp fans")
	assert_eq(SPRINTER_SHOT.count, 5, "five bullets per stamp")
	assert_gt(SPRINTER_SHOT.spread_deg, 0.0, "the fan has a spread")
	assert_not_null(SPRINTER_SHOT.bullet, "the fan names its bullet")
	assert_almost_eq(STAMP.fire_interval, 3.0, 0.001, "it stamps about every 3 seconds")
	assert_gt(STAMP.move.hold_time, STAMP.fire_interval, "it parks for several stamps")
	assert_gt(STAMP.hp, 2.0 * DART.hp, "the stamp press is tanky")

	var stamp := _build(STAMP, Vector2(900, 360))
	var emitter := stamp.get_component(Emitter) as Emitter
	assert_not_null(emitter, "the stamp press has an Emitter")
	assert_almost_eq(emitter.interval, STAMP.fire_interval, 0.001)
	for i in int(ceil((STAMP.fire_delay + 0.5) / DT)):
		stamp.tick(DT, _world)
		if emitter.shots_fired > 0:
			break
	assert_eq(emitter.shots_fired, 1, "it stamps once after its delay")
	assert_almost_eq(stamp.position.x, STAMP.move.stop_x, 1.0, "it is parked when it stamps")
	assert_eq(_field.count(BulletField.Team.ENEMY), SPRINTER_SHOT.count,
		"a stamp is a five-bullet fan")

	var pool := _field.pools[BulletField.Team.ENEMY]
	var step := SPRINTER_SHOT.spread_deg / float(SPRINTER_SHOT.count - 1)
	for i in SPRINTER_SHOT.count:
		assert_almost_eq(pool.vel[i].length(), SPRINTER_SHOT.speed, 1.0,
			"fan bullet %d keeps its speed" % i)
		assert_almost_eq(_angle(pool, i), _angle(pool, 0) + step * i, 0.5,
			"fan bullet %d sits on the arc" % i)
