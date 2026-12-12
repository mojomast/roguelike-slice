extends GutTest
## ENM-23: two data-only blood-level enemies. The Fibrin Weaver hangs back at
## the right edge and lays a wide, slow lattice every few seconds, and the
## Macrophage is a big slow damage sponge that never fires. Neither is wired
## into a stage.

const WEAVER: EnemyDef = preload("res://data/enemies/fibrin_weaver.tres")
const MACROPHAGE: EnemyDef = preload("res://data/enemies/macrophage.tres")
const WEB: PatternDef = preload("res://data/patterns/fibrin_web.tres")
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


func _weaver(at: Vector2 = Vector2(1240, 360)) -> Entity:
	var e := EnemyFactory.build(WEAVER, at)
	add_child_autofree(e)
	return e


func _macrophage(at: Vector2 = Vector2(1100, 360)) -> Entity:
	var e := EnemyFactory.build(MACROPHAGE, at)
	add_child_autofree(e)
	return e


func _angle(pool: BulletPool, slot: int) -> float:
	return fposmod(rad_to_deg(pool.vel[slot].angle()), 360.0)


func test_b38_blood_enemies_load_and_build() -> void:
	assert_eq(WEAVER.id, &"fibrin_weaver")
	assert_eq(MACROPHAGE.id, &"macrophage")
	assert_eq(WEAVER.display_name, "Fibrin Weaver")
	assert_eq(MACROPHAGE.display_name, "Macrophage")
	for def: EnemyDef in [WEAVER, MACROPHAGE]:
		assert_false(def.sprite_key.is_empty(), "%s names a sprite key" % def.id)
		assert_gt(def.size.x, 0.0, "%s has a width" % def.id)
		assert_gt(def.size.y, 0.0, "%s has a height" % def.id)
		assert_gt(def.hp, 0.0, "%s has hp" % def.id)
		assert_gt(def.hitbox_radius, 0.0, "%s has a hitbox" % def.id)
		assert_gt(def.points, 0, "%s scores" % def.id)

	assert_almost_eq(WEAVER.hp, 2.0 * DART.hp, 0.001, "the weaver has about 2 darts' hp")
	assert_almost_eq(MACROPHAGE.hp, 5.0 * DART.hp, 0.001, "the macrophage has about 5 darts' hp")

	assert_eq(WEAVER.patterns, [WEB], "the weaver carries the web")
	assert_eq(WEAVER.move.kind, MoveDef.Kind.HOVER, "the weaver holds near the right edge")
	assert_eq(MACROPHAGE.patterns, [], "the macrophage carries no bullets")
	assert_null(MACROPHAGE.death_pattern, "the macrophage does not burst on death")
	assert_eq(MACROPHAGE.move.kind, MoveDef.Kind.LINEAR, "the macrophage crawls across")

	var weaver := _weaver()
	var macrophage := _macrophage()
	for e: Entity in [weaver, macrophage]:
		assert_eq(e.team, Entity.Team.ENEMY)
		assert_not_null(e.health(), "%s has health" % e.entity_id)
		assert_not_null(e.get_component(Hitbox), "%s has a hitbox" % e.entity_id)
		assert_not_null(e.get_component(Mover), "%s moves" % e.entity_id)
		assert_not_null(e.get_component(SkinnedSprite), "%s draws a sprite" % e.entity_id)
	assert_not_null(weaver.get_component(Emitter), "the weaver fires its web")
	assert_null(macrophage.get_component(Emitter), "a bulletless macrophage has no emitter")

	assert_eq(weaver.entity_id, &"fibrin_weaver")
	assert_eq(macrophage.entity_id, &"macrophage")
	assert_eq(weaver.def, WEAVER)
	assert_eq(macrophage.def, MACROPHAGE)
	assert_almost_eq(weaver.health().max_hp, WEAVER.hp, 0.001)
	assert_almost_eq(macrophage.health().max_hp, MACROPHAGE.hp, 0.001)


func test_fibrin_weaver_lays_a_slow_web() -> void:
	assert_eq(WEB.id, &"fibrin_web")
	assert_not_null(WEB.bullet, "the web names its bullet")
	assert_eq(WEB.shape, PatternDef.Shape.FAN, "the web is a wide fan")
	assert_between(WEB.count, 7, 9, "the web is a lattice of 7-9 bullets")
	assert_gt(WEB.spread_deg, 90.0, "the lattice covers a wide arc")
	assert_lt(WEB.speed, 130.0, "the lattice drifts slowly")
	assert_almost_eq(WEB.angle_deg, 180.0, 0.001, "the lattice heads left")

	var weaver := _weaver()
	var emitter := weaver.get_component(Emitter) as Emitter
	assert_not_null(emitter, "the weaver has an Emitter")
	assert_almost_eq(emitter.interval, 3.0, 0.001, "it lays a web about every 3 s")
	assert_almost_eq(emitter.interval, WEAVER.fire_interval, 0.001)
	assert_almost_eq(emitter.initial_delay, WEAVER.fire_delay, 0.001)

	for i in int(ceil((WEAVER.fire_delay + 1.0) / DT)):
		weaver.tick(DT, _world)
		if emitter.shots_fired > 0:
			break
	assert_eq(emitter.shots_fired, 1, "the weaver lays its web after the delay")
	assert_eq(_field.count(BulletField.Team.ENEMY), WEB.count, "one web is eight bullets")
	assert_gt(weaver.position.x, 1000.0, "the weaver hangs back near the right edge")
	assert_almost_eq(weaver.position.x, WEAVER.move.stop_x, WEAVER.move.amplitude * 0.3 + 1.0,
		"it holds at its perch")

	var pool := _field.pools[BulletField.Team.ENEMY]
	var min_angle := 999.0
	var max_angle := -999.0
	var up := 0
	var down := 0
	for i in WEB.count:
		assert_almost_eq(pool.vel[i].length(), WEB.speed, 1.0,
			"web bullet %d keeps its speed" % i)
		assert_lt(pool.vel[i].x, 0.0, "web bullet %d drifts left" % i)
		var offset := fposmod(_angle(pool, i) - WEB.angle_deg + 180.0, 360.0) - 180.0
		min_angle = minf(min_angle, offset)
		max_angle = maxf(max_angle, offset)
		if pool.vel[i].y < 0.0:
			up += 1
		elif pool.vel[i].y > 0.0:
			down += 1
	assert_gt(max_angle - min_angle, WEB.spread_deg - 1.0, "the lattice spans the wide arc")
	assert_gt(up, 0, "the lattice fans above the midline")
	assert_gt(down, 0, "the lattice fans below the midline")

	var clock := [0.0]
	var marks := []
	emitter.fired.connect(func(_p: PatternDef) -> void: marks.append(clock[0]))
	var max_ticks := int(ceil((WEAVER.fire_interval + 0.5) / DT))
	for i in max_ticks:
		weaver.tick(DT, _world)
		clock[0] += DT
		if emitter.shots_fired >= 2:
			break
	assert_eq(marks.size(), 1, "the second web reuses the emitter's interval")
	assert_almost_eq(float(marks[0]), WEAVER.fire_interval, 0.05,
		"the next web is about one interval after the first")
	assert_eq(_field.count(BulletField.Team.ENEMY), WEB.count * 2,
		"two webs are sixteen bullets")


func test_macrophage_is_a_slow_tank() -> void:
	assert_gt(MACROPHAGE.hp, DART.hp * 4.0, "the macrophage soaks far more than a dart")
	assert_gt(MACROPHAGE.points, DART.points, "the tank is worth more score")
	assert_eq(MACROPHAGE.patterns, [], "the macrophage never fires")
	assert_eq(MACROPHAGE.move.kind, MoveDef.Kind.LINEAR, "it crawls in a straight line")
	assert_lt(MACROPHAGE.move.velocity.x, 0.0, "it crawls left")
	assert_almost_eq(MACROPHAGE.move.velocity.y, 0.0, 0.001, "it holds its lane")
	assert_lt(absf(MACROPHAGE.move.velocity.x), 100.0, "the crawl is slow")
	assert_gt(MACROPHAGE.size.x, DART.size.x, "the blob is wider than a dart")
	assert_gt(MACROPHAGE.size.y, DART.size.y, "the blob is taller than a dart")
	assert_gt(MACROPHAGE.hitbox_radius, DART.hitbox_radius, "its bulk is easy to hit")

	var macrophage := _macrophage()
	var health := macrophage.health()
	assert_not_null(health, "the macrophage has health")
	assert_null(macrophage.get_component(Emitter), "the macrophage carries no emitter")

	var start := macrophage.position
	assert_eq(_field.count(BulletField.Team.ENEMY), 0)
	for i in 120:
		macrophage.tick(DT, _world)
	assert_lt(macrophage.position.x, start.x, "it crawls left")
	assert_almost_eq(macrophage.position.x,
		start.x + MACROPHAGE.move.velocity.x * 120.0 * DT, 1.0, "it keeps its data speed")
	assert_almost_eq(macrophage.position.y, start.y, 0.001, "it crawls straight")
	assert_eq(_field.count(BulletField.Team.ENEMY), 0, "a macrophage never fires")

	assert_false(health.damage(1.0), "one dart does not kill it")
	assert_false(health.damage(1.0), "it soaks a second dart")
	assert_false(health.damage(1.0), "it soaks a third dart")
	assert_false(health.damage(1.0), "it soaks a fourth dart")
	assert_true(health.damage(1.0), "a fifth dart finally kills it")
