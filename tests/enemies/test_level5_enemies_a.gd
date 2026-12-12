extends GutTest
## ENM-L5A: three data-only level 5 enemies. A Piston Crawler rides the
## ground scroll and fires short aimed bursts, a Sinew Whip sweeps a wide
## sine and fires one fast aimed shot, and a Chrome Wasp sprays then dashes
## like the Hornet. None of them is wired into a stage here.
##
## The art bee still owns enemy_piston_crawler, enemy_sinew_whip and
## enemy_chrome_wasp, so these defs borrow the closest shipped sprite keys
## until that art lands.

const PISTON: EnemyDef = preload("res://data/enemies/piston_crawler.tres")
const SINEW: EnemyDef = preload("res://data/enemies/sinew_whip.tres")
const WASP: EnemyDef = preload("res://data/enemies/chrome_wasp.tres")
const DART: EnemyDef = preload("res://data/enemies/dart.tres")
const PISTON_SHOT: PatternDef = preload("res://data/patterns/piston_crawler_shot.tres")
const SINEW_SHOT: PatternDef = preload("res://data/patterns/sinew_whip_shot.tres")
const HORNET_SPRAY: PatternDef = preload("res://data/patterns/hornet_spray.tres")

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


func _build(def: EnemyDef, at: Vector2 = Vector2(1000, 300)) -> Entity:
	var e := EnemyFactory.build(def, at)
	add_child_autofree(e)
	return e


func test_level5_a_enemies_load_and_build() -> void:
	assert_eq(PISTON.id, &"piston_crawler")
	assert_eq(SINEW.id, &"sinew_whip")
	assert_eq(WASP.id, &"chrome_wasp")
	assert_eq(PISTON.display_name, "Piston Crawler")
	assert_eq(SINEW.display_name, "Sinew Whip")
	assert_eq(WASP.display_name, "Chrome Wasp")
	for def: EnemyDef in [PISTON, SINEW, WASP]:
		assert_false(def.sprite_key.is_empty(), "%s names a sprite key" % def.id)
		assert_gt(def.points, 0, "%s scores" % def.id)

	assert_almost_eq(PISTON.hp, 2.5 * DART.hp, 0.001, "about 2.5 darts' hp")
	assert_almost_eq(SINEW.hp, 1.5 * DART.hp, 0.001, "about 1.5 darts' hp")
	assert_almost_eq(WASP.hp, 1.8 * DART.hp, 0.001, "about 1.8 darts' hp")
	assert_eq(PISTON.sprite_key, "enemy_vein_crawler", "borrows crawler art for now")
	assert_eq(SINEW.sprite_key, "enemy_weaver", "borrows sine flyer art for now")
	assert_eq(WASP.sprite_key, "enemy_hornet", "borrows wasp art for now")

	assert_eq(PISTON.patterns.size(), 1, "the crawler carries one volley")
	assert_eq(PISTON.patterns[0], PISTON_SHOT)
	assert_eq(SINEW.patterns.size(), 1, "the whip carries one shot")
	assert_eq(SINEW.patterns[0], SINEW_SHOT)
	assert_eq(WASP.patterns.size(), 1, "the wasp carries one spray")
	assert_eq(WASP.patterns[0], HORNET_SPRAY, "the wasp reuses the hornet spray")
	assert_eq(HORNET_SPRAY.shape, PatternDef.Shape.FAN, "the reused spray is a fan")
	assert_true(HORNET_SPRAY.aimed, "the reused spray aims at the player")

	assert_eq(PISTON_SHOT.id, &"piston_crawler_shot")
	assert_eq(PISTON_SHOT.shape, PatternDef.Shape.FAN, "the burst is a narrow fan")
	assert_true(PISTON_SHOT.aimed, "the burst aims at the player")
	assert_gt(PISTON_SHOT.bursts, 1, "the burst fires more than once")
	assert_eq(SINEW_SHOT.id, &"sinew_whip_shot")
	assert_eq(SINEW_SHOT.count, 1, "the whip fires a single shot")
	assert_true(SINEW_SHOT.aimed, "the shot aims at the player")
	assert_gt(SINEW_SHOT.speed, HORNET_SPRAY.speed, "the whip shot is fast")

	for def: EnemyDef in [PISTON, SINEW, WASP]:
		var e := _build(def)
		assert_eq(e.def, def)
		assert_eq(e.entity_id, def.id)
		assert_eq(e.team, Entity.Team.ENEMY)
		assert_eq(e.points, def.points)
		var health := e.get_component(Health) as Health
		assert_not_null(health, "%s has health" % def.id)
		assert_almost_eq(health.max_hp, def.hp, 0.001, "%s uses its data hp" % def.id)
		var hitbox := e.get_component(Hitbox) as Hitbox
		assert_not_null(hitbox, "%s has a hitbox" % def.id)
		assert_almost_eq(hitbox.radius, def.hitbox_radius, 0.001)
		assert_not_null(e.get_component(Mover), "%s moves" % def.id)
		assert_not_null(e.get_component(Emitter), "%s fires" % def.id)
		assert_not_null(e.get_component(SkinnedSprite), "%s draws a sprite" % def.id)


func test_piston_crawler_is_defined() -> void:
	assert_eq(PISTON.id, &"piston_crawler")
	assert_eq(PISTON.move.kind, MoveDef.Kind.SCROLL, "it walks the ground scroll")
	assert_lt(PISTON.move.velocity.x, 0.0, "it crawls forward along the surface")
	assert_gt(PISTON.size.x, DART.size.x, "a bigger body than a dart")
	assert_gt(PISTON.hitbox_radius, DART.hitbox_radius, "a wider hitbox than a dart")

	var crawler := _build(PISTON, Vector2(1000, 300))
	var emitter := crawler.get_component(Emitter) as Emitter
	assert_not_null(emitter, "the crawler carries an Emitter")
	assert_almost_eq(emitter.interval, PISTON.fire_interval, 0.001)
	assert_eq(emitter.patterns, PISTON.patterns)

	var start_x := crawler.position.x
	for i in 60:
		crawler.tick(DT, _world)
	var expected := start_x - (_world.scroll_speed - PISTON.move.velocity.x) * 1.0
	assert_almost_eq(crawler.position.x, expected, 0.5, "it rides the scroll and crawls")
	assert_almost_eq(crawler.position.y, 300.0, 0.01, "it holds its surface line")

	var max_ticks := int(ceil((PISTON.fire_delay + 1.0) / DT))
	for i in max_ticks:
		crawler.tick(DT, _world)
		if emitter.shots_fired >= PISTON_SHOT.bursts:
			break
	assert_eq(emitter.shots_fired, PISTON_SHOT.bursts, "the burst fires every volley")
	assert_eq(_field.count(BulletField.Team.ENEMY), PISTON_SHOT.count * PISTON_SHOT.bursts,
		"each burst is a short two-bullet fan, twice")

	var pool := _field.pools[BulletField.Team.ENEMY]
	var to_player := (_world.player_pos - crawler.position).normalized()
	for i in _field.count(BulletField.Team.ENEMY):
		assert_almost_eq(pool.vel[i].length(), PISTON_SHOT.speed, 1.0,
			"burst bullet %d keeps its speed" % i)
		assert_gt(pool.vel[i].normalized().dot(to_player), 0.98,
			"burst bullet %d heads at the player" % i)


func test_chrome_wasp_is_defined() -> void:
	assert_eq(WASP.id, &"chrome_wasp")
	assert_eq(WASP.move.kind, MoveDef.Kind.DASH, "it dashes like a hornet")
	assert_gt(WASP.move.stop_x, 640.0, "it stops on the right side")
	assert_gt(WASP.move.dash_speed, 0.0, "it charges with a data speed")
	assert_gt(WASP.move.dash_delay, 0.0, "it telegraphs before the charge")
	assert_eq(WASP.patterns[0], HORNET_SPRAY, "it sprays the hornet fan before dashing")

	var wasp := _build(WASP, Vector2(1000, 320))
	var emitter := wasp.get_component(Emitter) as Emitter
	assert_not_null(emitter, "the wasp carries an Emitter")
	assert_almost_eq(emitter.interval, WASP.fire_interval, 0.001)

	for i in 25:
		wasp.tick(DT, _world)
	assert_almost_eq(wasp.position.x, WASP.move.stop_x, 0.01, "flies in to stop_x")
	var parked := wasp.position

	var max_ticks := int(ceil((WASP.fire_delay + 0.5) / DT))
	for i in max_ticks:
		wasp.tick(DT, _world)
		if emitter.shots_fired > 0:
			break
	assert_eq(emitter.shots_fired, 1, "it sprays while parked")
	assert_almost_eq(wasp.position.x, parked.x, 0.01, "the spray happens at stop_x")
	assert_eq(_field.count(BulletField.Team.ENEMY), HORNET_SPRAY.count,
		"a full five-bullet fan")

	var after_spray := wasp.position
	for i in int(ceil((WASP.move.dash_delay + 0.1) / DT)):
		wasp.tick(DT, _world)
	assert_gt((wasp.position - after_spray).length(), 50.0, "the dash follows the spray")
