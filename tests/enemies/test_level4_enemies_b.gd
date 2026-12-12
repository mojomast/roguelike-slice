extends GutTest
## ENM-L4B: three data-only level 4 enemies. Paint Can parks and fires a slow
## seven-bullet splat fan, Comic Bubble drifts and bursts into a ring when it
## dies, and Balloon Bomber drifts slowly while dropping a slow aimed bomb
## spread. None of them is wired into a stage. The sprite keys currently point
## at the closest shipped art (turret, clotter, bomber) until the level 4 art
## lands; the intended keys are enemy_paint_can, enemy_comic_bubble and
## enemy_balloon_bomber.

const PAINT: EnemyDef = preload("res://data/enemies/paint_can.tres")
const BUBBLE: EnemyDef = preload("res://data/enemies/comic_bubble.tres")
const BALLOON: EnemyDef = preload("res://data/enemies/balloon_bomber.tres")
const DART: EnemyDef = preload("res://data/enemies/dart.tres")
const PAINT_SHOT: PatternDef = preload("res://data/patterns/paint_can_shot.tres")
const BUBBLE_BURST: PatternDef = preload("res://data/patterns/comic_bubble_shot.tres")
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


func _paint(at: Vector2 = Vector2(1200, 300)) -> Entity:
	var e := EnemyFactory.build(PAINT, at)
	add_child_autofree(e)
	return e


func _bubble(at: Vector2 = Vector2(1100, 300)) -> Entity:
	var e := EnemyFactory.build(BUBBLE, at)
	add_child_autofree(e)
	return e


func _balloon(at: Vector2 = Vector2(1200, 260)) -> Entity:
	var e := EnemyFactory.build(BALLOON, at)
	add_child_autofree(e)
	return e


func test_level4_b_enemies_load_and_build() -> void:
	assert_eq(PAINT.id, &"paint_can")
	assert_eq(BUBBLE.id, &"comic_bubble")
	assert_eq(BALLOON.id, &"balloon_bomber")
	for def: EnemyDef in [PAINT, BUBBLE, BALLOON]:
		assert_false(def.display_name.is_empty(), "%s names itself" % def.id)
		assert_false(def.sprite_key.is_empty(), "%s names a sprite key" % def.id)
		assert_gt(def.points, 0, "%s scores" % def.id)
	assert_almost_eq(PAINT.hp, 2.5 * DART.hp, 0.001, "the paint can has about 2.5 darts' hp")
	assert_almost_eq(BUBBLE.hp, 1.2 * DART.hp, 0.001, "the comic bubble has about 1.2 darts' hp")
	assert_almost_eq(BALLOON.hp, 3.0 * DART.hp, 0.001, "the balloon bomber has about 3 darts' hp")

	assert_eq(PAINT.patterns, [PAINT_SHOT], "the paint can carries the splat fan")
	assert_eq(PAINT.move.kind, MoveDef.Kind.STOP_AND_GO, "the paint can parks on screen")
	assert_gt(PAINT.move.hold_time, 2.0, "it holds its parking spot for a while")
	assert_true(BUBBLE.patterns.is_empty(), "the comic bubble has no gun")
	assert_eq(BUBBLE.death_pattern, BUBBLE_BURST, "it bursts into a ring on death")
	assert_eq(BUBBLE_BURST.shape, PatternDef.Shape.RING, "the death burst is a full ring")
	assert_eq(BUBBLE.move.kind, MoveDef.Kind.SINE, "the bubble drifts and weaves")
	assert_eq(BALLOON.patterns, [PAINT_SHOT], "the balloon bomber drops its bomb spread")

	var paint := _paint()
	var bubble := _bubble()
	var balloon := _balloon()
	for e: Entity in [paint, bubble, balloon]:
		assert_eq(e.team, Entity.Team.ENEMY)
		assert_not_null(e.health(), "%s has health" % e.entity_id)
		assert_not_null(e.get_component(Hitbox), "%s has a hitbox" % e.entity_id)
		assert_not_null(e.get_component(Mover), "%s moves" % e.entity_id)
		assert_not_null(e.get_component(SkinnedSprite), "%s draws a sprite" % e.entity_id)
	assert_not_null(paint.get_component(Emitter), "the paint can fires")
	assert_null(bubble.get_component(Emitter), "the comic bubble never fires while alive")
	assert_not_null(bubble.get_component(DeathBurst), "the comic bubble bursts on death")
	assert_not_null(balloon.get_component(Emitter), "the balloon bomber fires")

	assert_eq(paint.entity_id, &"paint_can")
	assert_eq(bubble.entity_id, &"comic_bubble")
	assert_eq(balloon.entity_id, &"balloon_bomber")
	assert_almost_eq(paint.health().max_hp, PAINT.hp, 0.001)
	assert_almost_eq(bubble.health().max_hp, BUBBLE.hp, 0.001)
	assert_almost_eq(balloon.health().max_hp, BALLOON.hp, 0.001)


func test_paint_can_is_defined() -> void:
	assert_eq(PAINT.display_name, "Paint Can")
	assert_eq(PAINT_SHOT.id, &"paint_can_shot")
	assert_eq(PAINT_SHOT.shape, PatternDef.Shape.FAN, "the splat is a fan")
	assert_eq(PAINT_SHOT.count, 7, "seven splat bullets per volley")
	assert_gt(PAINT_SHOT.spread_deg, 0.0, "the fan covers an arc")
	assert_true(PAINT_SHOT.aimed, "the splat aims at the player")
	assert_not_null(PAINT_SHOT.bullet, "the splat names its bullet")
	assert_lt(PAINT_SHOT.speed, 300.0, "the splat is a readable speed")
	assert_almost_eq(PAINT.fire_interval, 3.0, 0.001, "a volley about every 3 s")
	assert_gt(PAINT.fire_delay, 0.0, "it waits before the first volley")

	var paint := _paint()
	var emitter := paint.get_component(Emitter) as Emitter
	assert_not_null(emitter, "the paint can has an Emitter")
	assert_almost_eq(emitter.interval, PAINT.fire_interval, 0.001)

	var spawned_before := _field.spawned_total
	for i in int(ceil((PAINT.fire_delay + 1.5) / DT)):
		paint.tick(DT, _world)
		if emitter.shots_fired > 0:
			break
	assert_eq(emitter.shots_fired, 1, "the paint can fires after its delay")
	assert_almost_eq(paint.position.x, PAINT.move.stop_x, 1.0,
		"it is parked where it fires")
	assert_eq(_field.spawned_total - spawned_before, PAINT_SHOT.count,
		"the volley is a seven-bullet splat fan")

	var pool := _field.pools[BulletField.Team.ENEMY]
	for i in PAINT_SHOT.count:
		assert_almost_eq(pool.vel[i].length(), PAINT_SHOT.speed, 1.0,
			"splat bullet %d keeps its speed" % i)

	var bubble := _bubble()
	bubble.tick(DT, _world)
	var burst := bubble.get_component(DeathBurst) as DeathBurst
	assert_not_null(burst, "the comic bubble carries a DeathBurst")
	spawned_before = _field.spawned_total
	assert_true(bubble.health().damage(bubble.health().max_hp), "the comic bubble died")
	assert_eq(_field.spawned_total - spawned_before, BUBBLE_BURST.count,
		"death releases an eight-bullet ring")


func test_balloon_bomber_is_defined() -> void:
	assert_eq(BALLOON.display_name, "Balloon Bomber")
	assert_lt(absf(BALLOON.move.velocity.x), 150.0, "the balloon drifts slowly")
	assert_eq(BALLOON.move.kind, MoveDef.Kind.LINEAR, "it keeps a steady drift")
	assert_almost_eq(BALLOON.fire_interval, 3.2, 0.001, "it bombs about every 3.2 s")
	assert_gt(BALLOON.fire_delay, 0.0, "it waits before the first drop")
	assert_true(PAINT_SHOT.aimed, "the bomb spread aims at the player")
	assert_lt(PAINT_SHOT.speed, 300.0, "the bombs are slow")

	var balloon := _balloon()
	var emitter := balloon.get_component(Emitter) as Emitter
	assert_not_null(emitter, "the balloon bomber has an Emitter")
	assert_almost_eq(emitter.interval, BALLOON.fire_interval, 0.001)

	var start_x := balloon.position.x
	for i in 60:
		balloon.tick(DT, _world)
	assert_almost_eq(balloon.position.x, start_x + BALLOON.move.velocity.x * 60.0 * DT, 1.0,
		"it drifts left at the data speed")

	var spawned_before := _field.spawned_total
	for i in int(ceil((BALLOON.fire_delay + 1.0) / DT)):
		balloon.tick(DT, _world)
		if emitter.shots_fired > 0:
			break
	assert_eq(emitter.shots_fired, 1, "the balloon bomber drops its bombs after its delay")
	assert_eq(_field.spawned_total - spawned_before, PAINT_SHOT.count,
		"one drop releases the whole bomb spread")
