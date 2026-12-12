extends GutTest
## ENM-20: two data-only blood enemies. A Bile Spitter is a slow drifting sac
## that lobs two slow, large amber globs at the player, and a Platelet Mine
## floats like mine.tres then bursts into an eight-bullet ring on death.
## Neither is wired into a stage.

const BILE_SPITTER: EnemyDef = preload("res://data/enemies/bile_spitter.tres")
const PLATELET_MINE: EnemyDef = preload("res://data/enemies/platelet_mine.tres")
const BILE_GLOB: PatternDef = preload("res://data/patterns/bile_glob.tres")
const PLATELET_BURST: PatternDef = preload("res://data/patterns/platelet_burst.tres")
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


func _spitter(at: Vector2 = Vector2(1000, 280)) -> Entity:
	var e := EnemyFactory.build(BILE_SPITTER, at)
	add_child_autofree(e)
	return e


func _platelet(at: Vector2 = Vector2(1000, 400)) -> Entity:
	var e := EnemyFactory.build(PLATELET_MINE, at)
	add_child_autofree(e)
	return e


func _angle(pool: BulletPool, slot: int) -> float:
	return fposmod(rad_to_deg(pool.vel[slot].angle()), 360.0)


func test_b31_blood_enemies_load_and_build() -> void:
	assert_eq(BILE_SPITTER.id, &"bile_spitter")
	assert_eq(PLATELET_MINE.id, &"platelet_mine")
	for def: EnemyDef in [BILE_SPITTER, PLATELET_MINE]:
		assert_false(def.display_name.is_empty(), "%s names itself" % def.id)
		assert_false(def.sprite_key.is_empty(), "%s names a sprite key" % def.id)
		assert_gt(def.points, 0, "%s scores" % def.id)

	assert_almost_eq(BILE_SPITTER.hp, 2.5 * DART.hp, 0.001,
		"the bile spitter has about 2.5 darts' hp")
	assert_almost_eq(PLATELET_MINE.hp, DART.hp, 0.001, "the platelet mine has about one dart's hp")

	assert_eq(BILE_SPITTER.patterns, [BILE_GLOB], "the spitter carries the bile glob")
	assert_null(BILE_SPITTER.death_pattern, "the spitter does not burst on death")
	assert_eq(BILE_SPITTER.move.kind, MoveDef.Kind.SINE, "the spitter drifts on a sine")

	assert_true(PLATELET_MINE.patterns.is_empty(), "the mine carries no bullets")
	assert_eq(PLATELET_MINE.death_pattern, PLATELET_BURST, "the mine bursts on death")
	assert_eq(PLATELET_MINE.move.kind, MoveDef.Kind.SINE, "the mine floats like mine.tres")

	var spitter := _spitter()
	var platelet := _platelet()
	for e: Entity in [spitter, platelet]:
		assert_eq(e.team, Entity.Team.ENEMY)
		assert_not_null(e.health(), "%s has health" % e.entity_id)
		assert_not_null(e.get_component(Hitbox), "%s has a hitbox" % e.entity_id)
		assert_not_null(e.get_component(Mover), "%s moves" % e.entity_id)
		assert_not_null(e.get_component(SkinnedSprite), "%s draws a sprite" % e.entity_id)
	assert_not_null(spitter.get_component(Emitter), "the spitter fires its glob")
	assert_null(spitter.get_component(DeathBurst), "the spitter has no death burst")
	assert_null(platelet.get_component(Emitter), "a bulletless mine has no emitter")
	assert_not_null(platelet.get_component(DeathBurst), "the mine fires on death")

	assert_eq(spitter.entity_id, &"bile_spitter")
	assert_eq(platelet.entity_id, &"platelet_mine")
	assert_almost_eq(spitter.health().max_hp, BILE_SPITTER.hp, 0.001)
	assert_almost_eq(platelet.health().max_hp, PLATELET_MINE.hp, 0.001)


func test_bile_spitter_lobs_slow_globs() -> void:
	assert_eq(BILE_GLOB.id, &"bile_glob")
	assert_eq(BILE_GLOB.shape, PatternDef.Shape.FAN, "the glob is a narrow fan")
	assert_eq(BILE_GLOB.count, 2, "two globs per volley")
	assert_true(BILE_GLOB.aimed, "each volley aims at the player")
	assert_lt(BILE_GLOB.speed, 200.0, "the globs are slow")
	assert_not_null(BILE_GLOB.bullet, "the glob names its bullet")
	assert_gt(BILE_GLOB.bullet.visual_size.x, 28.0, "the glob is large")
	var amber := BILE_GLOB.bullet.color
	assert_gt(amber.r, 0.9, "the glob is amber: strong red")
	assert_gt(amber.g, 0.6, "the glob is amber: warm green")
	assert_lt(amber.b, 0.4, "the glob is amber: low blue")

	assert_lt(absf(BILE_SPITTER.move.velocity.x), 100.0, "the spitter drifts slowly")
	assert_gt(BILE_SPITTER.move.amplitude, 0.0, "the drift includes a gentle bob")
	assert_almost_eq(BILE_SPITTER.fire_interval, 2.0, 0.001, "it lobs about every two seconds")

	var spitter := _spitter()
	var emitter := spitter.get_component(Emitter) as Emitter
	assert_not_null(emitter, "the spitter has an Emitter")
	assert_almost_eq(emitter.interval, BILE_SPITTER.fire_interval, 0.001)

	for i in int(ceil((BILE_SPITTER.fire_delay + 1.0) / DT)):
		spitter.tick(DT, _world)
		if emitter.shots_fired > 0:
			break
	assert_eq(emitter.shots_fired, 1, "the spitter lobs once after its delay")
	assert_eq(_field.count(BulletField.Team.ENEMY), BILE_GLOB.count,
		"one volley is two globs")

	var pool := _field.pools[BulletField.Team.ENEMY]
	var to_player := (_world.player_pos - spitter.position).normalized()
	for i in BILE_GLOB.count:
		assert_almost_eq(pool.vel[i].length(), BILE_GLOB.speed, 1.0,
			"glob %d keeps its slow speed" % i)
		assert_gt(pool.vel[i].normalized().dot(to_player), 0.98,
			"glob %d heads at the player" % i)


func test_platelet_mine_bursts_on_death() -> void:
	assert_eq(PLATELET_BURST.id, &"platelet_burst")
	assert_eq(PLATELET_BURST.shape, PatternDef.Shape.RING, "the burst is a full ring")
	assert_eq(PLATELET_BURST.count, 8, "eight bullets cover the ring")
	assert_lt(PLATELET_BURST.speed, 120.0, "the ring is slow")
	assert_not_null(PLATELET_BURST.bullet, "the burst names its bullet")
	assert_lt(PLATELET_BURST.bullet.visual_size.x, 20.0, "the ring bullets are small")
	assert_lt(PLATELET_BURST.bullet.visual_size.y, 20.0, "the ring bullets are small")

	assert_lt(PLATELET_MINE.move.velocity.x, 0.0, "the mine drifts left")
	assert_lt(absf(PLATELET_MINE.move.velocity.x), 100.0, "the drift is slow")
	assert_gt(PLATELET_MINE.move.amplitude, 0.0, "it bobs on a gentle sine")

	var platelet := _platelet()
	var burst := platelet.get_component(DeathBurst) as DeathBurst
	assert_not_null(burst, "the mine carries a DeathBurst")
	assert_eq(burst.pattern, PLATELET_BURST, "the factory reads the death pattern from data")

	platelet.tick(DT, _world)
	assert_eq(_field.count(BulletField.Team.ENEMY), 0, "nothing fires before death")

	var expected := PLATELET_BURST.bullets_at_rank(_world.rank)
	assert_true(platelet.health().damage(platelet.health().max_hp), "the mine died")
	assert_eq(_field.count(BulletField.Team.ENEMY), expected,
		"death fires the whole eight-bullet ring")
	assert_true(burst.done, "the burst reports finished")

	var pool := _field.pools[BulletField.Team.ENEMY]
	var base := _angle(pool, 0)
	for i in PLATELET_BURST.count:
		assert_almost_eq(pool.vel[i].length(), PLATELET_BURST.speed, 1.0,
			"ring bullet %d keeps its speed" % i)
		assert_almost_eq(fposmod(_angle(pool, i) - base, 360.0),
			360.0 * i / PLATELET_BURST.count, 0.5,
			"ring bullet %d keeps its even spacing" % i)

	platelet.health().damage(1.0)
	assert_eq(_field.count(BulletField.Team.ENEMY), expected,
		"the death volley never fires twice")
