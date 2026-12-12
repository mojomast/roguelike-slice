extends GutTest
## ENM-L5C: three data-only biomechanical enemies for level 5. A Coolant
## Leech slithers and fires aimed pairs, a Rivet Mine drifts then bursts into
## a ring when killed, and a Gear Grinder rolls straight left before speeding
## up. None of them is wired into a stage.

const LEECH: EnemyDef = preload("res://data/enemies/coolant_leech.tres")
const MINE: EnemyDef = preload("res://data/enemies/rivet_mine.tres")
const GRINDER: EnemyDef = preload("res://data/enemies/gear_grinder.tres")
const DART: EnemyDef = preload("res://data/enemies/dart.tres")
const LEECH_SHOT: PatternDef = preload("res://data/patterns/coolant_leech_shot.tres")
const MINE_SHOT: PatternDef = preload("res://data/patterns/rivet_mine_shot.tres")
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


func _leech(at: Vector2 = Vector2(1000, 300)) -> Entity:
	var e := EnemyFactory.build(LEECH, at)
	add_child_autofree(e)
	return e


func _mine(at: Vector2 = Vector2(900, 300)) -> Entity:
	var e := EnemyFactory.build(MINE, at)
	add_child_autofree(e)
	return e


func _grinder(at: Vector2 = Vector2(900, 300)) -> Entity:
	var e := EnemyFactory.build(GRINDER, at)
	add_child_autofree(e)
	return e


func test_level5_c_enemies_load_and_build() -> void:
	assert_eq(LEECH.id, &"coolant_leech")
	assert_eq(MINE.id, &"rivet_mine")
	assert_eq(GRINDER.id, &"gear_grinder")
	for def: EnemyDef in [LEECH, MINE, GRINDER]:
		assert_false(def.display_name.is_empty(), "%s names itself" % def.id)
		assert_false(def.sprite_key.is_empty(), "%s names a sprite key" % def.id)
		assert_gt(def.points, 0, "%s scores" % def.id)
	assert_ne(LEECH.id, &"leech", "the coolant leech does not reuse an existing id")
	assert_ne(MINE.id, &"mine", "the rivet mine does not reuse an existing id")
	assert_ne(GRINDER.id, &"dart", "the gear grinder does not reuse an existing id")

	assert_almost_eq(LEECH.hp, 1.8 * DART.hp, 0.001, "the leech has about 1.8 darts' hp")
	assert_almost_eq(MINE.hp, 1.5 * DART.hp, 0.001, "the mine has about 1.5 darts' hp")
	assert_almost_eq(GRINDER.hp, 3.0 * DART.hp, 0.001, "the grinder has about 3 darts' hp")

	var leech := _leech()
	var mine := _mine()
	var grinder := _grinder()
	for e: Entity in [leech, mine, grinder]:
		assert_eq(e.team, Entity.Team.ENEMY)
		assert_not_null(e.health(), "%s has health" % e.entity_id)
		assert_not_null(e.get_component(Hitbox), "%s has a hitbox" % e.entity_id)
		assert_not_null(e.get_component(Mover), "%s moves" % e.entity_id)
		assert_not_null(e.get_component(SkinnedSprite), "%s draws a sprite" % e.entity_id)
	assert_not_null(leech.get_component(Emitter), "the leech fires aimed pairs")
	assert_not_null(mine.get_component(DeathBurst), "the mine bursts on death")
	assert_null(mine.get_component(Emitter), "a drifting mine has no emitter")
	assert_null(grinder.get_component(Emitter), "the grinder carries no bullets")
	assert_null(grinder.get_component(DeathBurst), "the grinder does not burst on death")

	assert_eq(leech.entity_id, &"coolant_leech")
	assert_eq(mine.entity_id, &"rivet_mine")
	assert_eq(grinder.entity_id, &"gear_grinder")
	assert_almost_eq(leech.health().max_hp, LEECH.hp, 0.001)
	assert_almost_eq(mine.health().max_hp, MINE.hp, 0.001)
	assert_almost_eq(grinder.health().max_hp, GRINDER.hp, 0.001)
	assert_eq(mine.get_component(DeathBurst).pattern, MINE_SHOT)

	assert_eq(LEECH.move.kind, MoveDef.Kind.SINE, "the leech slithers")
	assert_eq(MINE.move.kind, MoveDef.Kind.SINE, "the mine drifts")
	assert_gt(MINE.move.amplitude, 0.0, "the mine bobs on a gentle sine")

	assert_eq(MINE_SHOT.id, &"rivet_mine_shot")
	assert_eq(MINE_SHOT.shape, PatternDef.Shape.RING, "the mine dies in a ring")
	assert_eq(MINE_SHOT.count, 8, "eight rivets cover the ring")
	assert_lt(MINE_SHOT.speed, 140.0, "the ring is slow")
	assert_not_null(MINE_SHOT.bullet, "the ring names its bullet")


func test_coolant_leech_is_defined() -> void:
	assert_eq(LEECH_SHOT.id, &"coolant_leech_shot")
	assert_eq(LEECH_SHOT.shape, PatternDef.Shape.FAN, "the shot is a narrow pair")
	assert_eq(LEECH_SHOT.count, 2, "two bullets per shot")
	assert_true(LEECH_SHOT.aimed, "each pair aims at the player")
	assert_eq(LEECH_SHOT.bursts, 1, "the pair is a single burst")
	assert_lt(LEECH_SHOT.speed, 300.0, "the shot is a readable speed")
	assert_eq(LEECH.patterns, [LEECH_SHOT], "the leech carries the shot")
	assert_almost_eq(LEECH.fire_interval, 2.4, 0.001, "it fires about every 2.4 s")

	var leech := _leech()
	var emitter := leech.get_component(Emitter) as Emitter
	assert_not_null(emitter, "the leech has an Emitter")
	assert_almost_eq(emitter.interval, LEECH.fire_interval, 0.001)

	for i in int(ceil((LEECH.fire_delay + 1.0) / DT)):
		leech.tick(DT, _world)
		if emitter.shots_fired > 0:
			break
	assert_eq(emitter.shots_fired, 1, "the leech fires after its delay")
	assert_eq(_field.count(BulletField.Team.ENEMY), LEECH_SHOT.count,
		"one volley is a two-bullet pair")

	var pool := _field.pools[BulletField.Team.ENEMY]
	var to_player := (_world.player_pos - leech.global_position).normalized()
	for i in LEECH_SHOT.count:
		assert_almost_eq(pool.vel[i].length(), LEECH_SHOT.speed, 1.0,
			"pair bullet %d keeps its speed" % i)
		assert_gt(pool.vel[i].normalized().dot(to_player), 0.98,
			"pair bullet %d heads at the player" % i)


func test_gear_grinder_is_defined() -> void:
	assert_true(GRINDER.patterns.is_empty(), "the grinder carries no bullets")
	assert_null(GRINDER.death_pattern, "the grinder does not burst on death")
	assert_eq(GRINDER.move.kind, MoveDef.Kind.STOP_AND_GO, "it rolls in then accelerates")
	assert_almost_eq(GRINDER.move.amplitude, 0.0, 0.001, "it rolls in a straight line")
	assert_almost_eq(GRINDER.move.hold_time, 0.0, 0.001, "it never stops")
	assert_lt(GRINDER.move.velocity.x, 0.0, "it rolls left")
	assert_lt(GRINDER.move.exit_velocity.x, GRINDER.move.velocity.x,
		"it speeds up after the roll")

	var grinder := _grinder(Vector2(GRINDER.move.stop_x + 5.0, 300))
	var start_x := grinder.position.x
	for i in 120:
		grinder.tick(DT, _world)
	assert_lt(grinder.position.x, GRINDER.move.stop_x,
		"it rolls through its point and speeds away")
	assert_lt(grinder.position.x, start_x, "it keeps heading left")
	assert_almost_eq(grinder.position.y, 300.0, 0.01, "it stays on its lane")
