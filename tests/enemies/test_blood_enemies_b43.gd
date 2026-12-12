extends GutTest
## ENM-25: two data-only blood enemies for level 3. A Neutrophil darts in on
## a shallow curve and spits a fast aimed pair, and a Thrombus crawls straight
## left as a slow heavy blocker. Neither is wired into a stage.

const NEUTROPHIL: EnemyDef = preload("res://data/enemies/neutrophil.tres")
const THROMBUS: EnemyDef = preload("res://data/enemies/thrombus.tres")
const DART: EnemyDef = preload("res://data/enemies/dart.tres")
const CLOTTER: EnemyDef = preload("res://data/enemies/clotter.tres")
const NEUTROPHIL_SPIT: PatternDef = preload("res://data/patterns/neutrophil_spit.tres")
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
	_world.player_pos = Vector2(200, 400)


func after_each() -> void:
	_field.dispose()
	_field.free()
	_combat.dispose()


func _neutrophil(at: Vector2 = Vector2(1100, 300)) -> Entity:
	var e := EnemyFactory.build(NEUTROPHIL, at)
	add_child_autofree(e)
	return e


func _thrombus(at: Vector2 = Vector2(1000, 320)) -> Entity:
	var e := EnemyFactory.build(THROMBUS, at)
	add_child_autofree(e)
	return e


func _ticks_until_shots(e: Entity, emitter: Emitter, target: int, max_ticks: int) -> int:
	for i in max_ticks:
		e.tick(DT, _world)
		if emitter.shots_fired >= target:
			return i + 1
	return -1


func test_b43_blood_enemies_load_and_build() -> void:
	assert_eq(NEUTROPHIL.id, &"neutrophil")
	assert_eq(THROMBUS.id, &"thrombus")
	for def: EnemyDef in [NEUTROPHIL, THROMBUS]:
		assert_false(def.display_name.is_empty(), "%s names itself" % def.id)
		assert_false(def.sprite_key.is_empty(), "%s names a sprite key" % def.id)
		assert_gt(def.points, 0, "%s scores" % def.id)

	assert_almost_eq(NEUTROPHIL.hp, 1.2 * DART.hp, 0.001, "the neutrophil has about 1.2 darts' hp")
	assert_almost_eq(THROMBUS.hp, 6.0 * DART.hp, 0.001, "the thrombus has about 6 darts' hp")

	assert_eq(NEUTROPHIL.patterns, [NEUTROPHIL_SPIT], "the neutrophil carries its spit")
	assert_null(NEUTROPHIL.death_pattern, "the neutrophil does not burst on death")
	assert_eq(NEUTROPHIL.move.kind, MoveDef.Kind.HOMING_Y, "the neutrophil curves toward the player")
	assert_lt(NEUTROPHIL.move.velocity.x, 0.0, "it darts in from the right")
	assert_gt(NEUTROPHIL.move.homing_rate, 0.0, "its curve steers toward the player's lane")
	assert_lt(NEUTROPHIL.move.homing_rate, 3.0, "the curve stays shallow")

	assert_true(THROMBUS.patterns.is_empty(), "the thrombus carries no bullets")
	assert_null(THROMBUS.death_pattern, "the thrombus does not burst on death")
	assert_eq(THROMBUS.move.kind, MoveDef.Kind.LINEAR, "the thrombus crawls on a straight line")
	assert_lt(THROMBUS.move.velocity.x, 0.0, "it crawls left")
	assert_eq(THROMBUS.move.velocity.y, 0.0, "it keeps its lane")
	assert_gt(THROMBUS.points, CLOTTER.points * 2, "the thrombus is worth a lot of score")

	var neutrophil := _neutrophil()
	var thrombus := _thrombus()
	for e: Entity in [neutrophil, thrombus]:
		assert_eq(e.team, Entity.Team.ENEMY)
		assert_not_null(e.health(), "%s has health" % e.entity_id)
		assert_not_null(e.get_component(Hitbox), "%s has a hitbox" % e.entity_id)
		assert_not_null(e.get_component(Mover), "%s moves" % e.entity_id)
		assert_not_null(e.get_component(SkinnedSprite), "%s draws a sprite" % e.entity_id)
	assert_not_null(neutrophil.get_component(Emitter), "the neutrophil fires its spit")
	assert_null(thrombus.get_component(Emitter), "a bulletless thrombus has no emitter")

	assert_eq(neutrophil.entity_id, &"neutrophil")
	assert_eq(thrombus.entity_id, &"thrombus")
	assert_almost_eq(neutrophil.health().max_hp, NEUTROPHIL.hp, 0.001)
	assert_almost_eq(thrombus.health().max_hp, THROMBUS.hp, 0.001)


func test_neutrophil_spits_a_fast_aimed_pair() -> void:
	assert_eq(NEUTROPHIL_SPIT.id, &"neutrophil_spit")
	assert_eq(NEUTROPHIL_SPIT.shape, PatternDef.Shape.FAN, "the spit is a narrow fan")
	assert_eq(NEUTROPHIL_SPIT.count, 2, "two bullets per spit")
	assert_true(NEUTROPHIL_SPIT.aimed, "each spit aims at the player")
	assert_eq(NEUTROPHIL_SPIT.bursts, 1, "the spit is a short single burst")
	assert_gt(NEUTROPHIL_SPIT.speed, 400.0, "the spit is fast")
	assert_not_null(NEUTROPHIL_SPIT.bullet, "the spit names its bullet")

	var neutrophil := _neutrophil()
	var emitter := neutrophil.get_component(Emitter) as Emitter
	assert_not_null(emitter, "the neutrophil carries an Emitter")
	assert_almost_eq(emitter.interval, NEUTROPHIL.fire_interval, 0.001)
	assert_almost_eq(emitter.interval, 1.6, 0.001, "it spits about every 1.6 s")

	var start := neutrophil.position
	for i in 20:
		neutrophil.tick(DT, _world)
	assert_lt(neutrophil.position.x, start.x, "the neutrophil keeps darting left")
	assert_gt(neutrophil.position.y, start.y, "its shallow curve follows the player below")
	assert_lt(neutrophil.position.y, _world.player_pos.y,
		"the curve does not snap onto the player's lane")

	var first_tick := _ticks_until_shots(neutrophil,
		emitter, 1, int(ceil((NEUTROPHIL.fire_delay + 1.0) / DT)))
	assert_gt(first_tick, 0, "the neutrophil spits after its delay")
	assert_eq(emitter.shots_fired, 1, "one spit per trigger")
	assert_eq(_field.count(BulletField.Team.ENEMY), NEUTROPHIL_SPIT.count,
		"one spit is a two-bullet pair")

	var pool := _field.pools[BulletField.Team.ENEMY]
	var to_player := (_world.player_pos - neutrophil.position).normalized()
	for i in NEUTROPHIL_SPIT.count:
		assert_almost_eq(pool.vel[i].length(), NEUTROPHIL_SPIT.speed, 1.0,
			"spit bullet %d keeps its speed" % i)
		assert_gt(pool.vel[i].normalized().dot(to_player), 0.98,
			"spit bullet %d heads at the player" % i)

	var second_tick := _ticks_until_shots(neutrophil, emitter, 2, 200)
	assert_gt(second_tick, 0, "the neutrophil spits again")
	var gap := float(second_tick) * DT
	assert_almost_eq(gap, NEUTROPHIL.fire_interval, 0.05, "the pair repeats on its interval")
	assert_eq(emitter.shots_fired, 2, "the second spit fires once")
	assert_eq(_field.count(BulletField.Team.ENEMY), NEUTROPHIL_SPIT.count * 2,
		"two spits leave two pairs")



func test_thrombus_is_a_slow_heavy_blocker() -> void:
	assert_lt(absf(THROMBUS.move.velocity.x), 100.0, "the thrombus crawls")
	assert_gt(THROMBUS.size.x, NEUTROPHIL.size.x, "the thrombus is the bigger body")
	assert_gt(THROMBUS.size.y, NEUTROPHIL.size.y, "the thrombus is the bulkier body")
	assert_gt(THROMBUS.hitbox_radius, NEUTROPHIL.hitbox_radius, "it soaks shots on a wider hitbox")
	assert_gt(THROMBUS.points, 500, "the thrombus pays a heavy bounty")

	var thrombus := _thrombus()
	var start := thrombus.position
	assert_eq(_field.count(BulletField.Team.ENEMY), 0)

	for i in 60:
		thrombus.tick(DT, _world)

	assert_almost_eq(thrombus.position.x,
		start.x + THROMBUS.move.velocity.x * 60.0 * DT, 0.01,
		"it keeps its slow data speed")
	assert_almost_eq(thrombus.position.y, start.y, 0.01, "it does not weave")
	assert_eq(_field.count(BulletField.Team.ENEMY), 0, "a thrombus never fires")
	assert_eq(thrombus.health().hp, THROMBUS.hp, "it is still at full health")
