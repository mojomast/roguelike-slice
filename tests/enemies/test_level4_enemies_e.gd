extends GutTest
## ENM-L4E: three data-only level 4 enemies. A Glue Gunner parks and lobs slow
## sticky blobs in a two-way arc, a Scribble Wisp zigzags left quickly and
## fires one aimed shot, and an Origami Crane glides in a slow wave with no
## bullets. None of them is wired into a stage.

const GLUE: EnemyDef = preload("res://data/enemies/glue_gunner.tres")
const WISP: EnemyDef = preload("res://data/enemies/scribble_wisp.tres")
const CRANE: EnemyDef = preload("res://data/enemies/origami_crane.tres")
const GLUE_SHOT: PatternDef = preload("res://data/patterns/glue_gunner_shot.tres")
const WISP_SHOT: PatternDef = preload("res://data/patterns/scribble_wisp_shot.tres")
const DART: EnemyDef = preload("res://data/enemies/dart.tres")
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


func test_level4_e_enemies_load_and_build() -> void:
	assert_eq(GLUE.id, &"glue_gunner")
	assert_eq(WISP.id, &"scribble_wisp")
	assert_eq(CRANE.id, &"origami_crane")
	for def: EnemyDef in [GLUE, WISP, CRANE]:
		assert_false(def.display_name.is_empty(), "%s names itself" % def.id)
		assert_false(def.sprite_key.is_empty(), "%s names a sprite key" % def.id)
		assert_gt(def.points, 0, "%s scores" % def.id)
		assert_not_null(def.move, "%s moves" % def.id)

	assert_almost_eq(GLUE.hp, 2.5 * DART.hp, 0.001, "the glue gunner has about 2.5 darts' hp")
	assert_almost_eq(WISP.hp, 1.2 * DART.hp, 0.001, "the scribble wisp has about 1.2 darts' hp")
	assert_almost_eq(CRANE.hp, 1.0 * DART.hp, 0.001, "the origami crane has about 1 dart's hp")

	assert_eq(GLUE.patterns, [GLUE_SHOT], "the glue gunner carries its arc")
	assert_eq(WISP.patterns, [WISP_SHOT], "the scribble wisp carries its shot")
	assert_true(CRANE.patterns.is_empty(), "the origami crane carries no bullets")
	assert_null(CRANE.death_pattern, "the origami crane does not burst on death")

	var glue := _build(GLUE, Vector2(1100, 320))
	var wisp := _build(WISP, Vector2(1000, 300))
	var crane := _build(CRANE, Vector2(1000, 400))
	for e: Entity in [glue, wisp, crane]:
		assert_eq(e.team, Entity.Team.ENEMY)
		assert_not_null(e.health(), "%s has health" % e.entity_id)
		assert_not_null(e.get_component(Hitbox), "%s has a hitbox" % e.entity_id)
		assert_not_null(e.get_component(Mover), "%s moves" % e.entity_id)
		assert_not_null(e.get_component(SkinnedSprite), "%s draws a sprite" % e.entity_id)
	assert_not_null(glue.get_component(Emitter), "the glue gunner fires")
	assert_not_null(wisp.get_component(Emitter), "the scribble wisp fires")
	assert_null(crane.get_component(Emitter), "a bulletless origami crane has no emitter")

	assert_eq(glue.entity_id, &"glue_gunner")
	assert_eq(wisp.entity_id, &"scribble_wisp")
	assert_eq(crane.entity_id, &"origami_crane")
	assert_almost_eq(glue.health().max_hp, GLUE.hp, 0.001)
	assert_almost_eq(wisp.health().max_hp, WISP.hp, 0.001)
	assert_almost_eq(crane.health().max_hp, CRANE.hp, 0.001)


func test_glue_gunner_is_defined() -> void:
	assert_eq(GLUE.id, &"glue_gunner")
	assert_eq(GLUE.move.kind, MoveDef.Kind.STOP_AND_GO, "the glue gunner parks before lobbing")
	assert_lt(GLUE.move.velocity.x, 0.0, "it flies in from the right")
	assert_gt(GLUE.move.hold_time, GLUE.fire_interval, "it holds for more than one lob")
	assert_almost_eq(GLUE.fire_interval, 2.8, 0.001, "a lob about every 2.8 s")

	assert_eq(GLUE_SHOT.id, &"glue_gunner_shot")
	assert_eq(GLUE_SHOT.shape, PatternDef.Shape.FAN, "the lob is a two-way arc")
	assert_eq(GLUE_SHOT.count, 2, "two blobs per lob")
	assert_true(GLUE_SHOT.aimed, "the arc aims at the player")
	assert_lt(GLUE_SHOT.speed, 180.0, "the glue blobs are slow")
	assert_not_null(GLUE_SHOT.bullet, "the lob names its bullet")

	var e := _build(GLUE, Vector2(1100, 320))
	var emitter := e.get_component(Emitter) as Emitter
	assert_not_null(emitter, "the glue gunner has an Emitter")
	assert_almost_eq(emitter.interval, GLUE.fire_interval, 0.001)
	assert_almost_eq(emitter.initial_delay, GLUE.fire_delay, 0.001)

	for i in 180:
		e.tick(DT, _world)
		if e.position.x <= GLUE.move.stop_x + 0.01:
			break
	assert_almost_eq(e.position.x, GLUE.move.stop_x, 0.01, "it parks at stop_x")

	_world.player_pos = Vector2(200, 520)
	for i in int(ceil((GLUE.fire_delay + 0.5) / DT)):
		e.tick(DT, _world)
		if emitter.shots_fired > 0:
			break
	assert_eq(emitter.shots_fired, 1, "it lobs once after its delay")
	assert_almost_eq(e.position.x, GLUE.move.stop_x, 0.01, "it is still parked when it lobs")
	assert_eq(_field.count(BulletField.Team.ENEMY), GLUE_SHOT.count,
		"one lob is a two-blob arc")

	var pool := _field.pools[BulletField.Team.ENEMY]
	var to_player := (_world.player_pos - e.position).normalized()
	for i in GLUE_SHOT.count:
		assert_almost_eq(pool.vel[i].length(), GLUE_SHOT.speed, 0.001,
			"glue blob %d keeps its slow speed" % i)
		assert_gt(pool.vel[i].normalized().dot(to_player), 0.9,
			"glue blob %d heads broadly at the player" % i)
	assert_almost_eq(fposmod(_angle(pool, 1) - _angle(pool, 0), 360.0), GLUE_SHOT.spread_deg,
		0.5, "the two blobs sit on the arc")


func test_origami_crane_is_defined() -> void:
	assert_eq(CRANE.id, &"origami_crane")
	assert_eq(CRANE.move.kind, MoveDef.Kind.SINE, "the origami crane glides on a wave")
	assert_lt(CRANE.move.velocity.x, -100.0, "it glides left")
	assert_gt(CRANE.move.amplitude, 20.0, "the wave has visible travel")
	assert_lt(CRANE.move.frequency, 1.0, "the wave is slow")
	assert_almost_eq(CRANE.hp, DART.hp, 0.001, "it is as frail as a dart")
	assert_true(CRANE.patterns.is_empty(), "it never fires")

	var e := _build(CRANE, Vector2(1000, 400))
	assert_null(e.get_component(Emitter), "a bulletless crane has no emitter")
	assert_eq(_field.count(BulletField.Team.ENEMY), 0, "the field starts empty")
	var start := e.position
	for i in 30:
		e.tick(DT, _world)
	assert_lt(e.position.x, start.x, "it glides left")
	assert_almost_eq(e.position.x, start.x + CRANE.move.velocity.x * 30.0 * DT, 1.0,
		"it keeps its data speed")
	assert_gt(absf(e.position.y - start.y), 10.0, "it is riding the wave")
	assert_eq(_field.count(BulletField.Team.ENEMY), 0, "it never fires a bullet")
