extends GutTest
## ENM-24: two more data-only blood-level enemies. A Lymph Node is a slow,
## swollen holdout that hovers near its stop point and fires an eight-bullet
## ring every 2.5 s. A Prion is a tiny fast folded-protein shard that drifts
## left on a gentle sine and carries no bullets. Neither enemy is wired into a
## stage; the .tres files drive every value.

const LYMPH: EnemyDef = preload("res://data/enemies/lymph_node.tres")
const PRION: EnemyDef = preload("res://data/enemies/prion.tres")
const LYMPH_BURST: PatternDef = preload("res://data/patterns/lymph_burst.tres")
const DART: EnemyDef = preload("res://data/enemies/dart.tres")
const DT := 1.0 / 60.0
## A loose pair leaves this much vertical air between the two shards.
const PAIR_GAP := 44.0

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


func _lymph(at: Vector2 = Vector2(1300, 360)) -> Entity:
	var e := EnemyFactory.build(LYMPH, at)
	add_child_autofree(e)
	return e


func _prion(at: Vector2 = Vector2(1100, 300)) -> Entity:
	var e := EnemyFactory.build(PRION, at)
	add_child_autofree(e)
	return e


func _angle(pool: BulletPool, slot: int) -> float:
	return fposmod(rad_to_deg(pool.vel[slot].angle()), 360.0)


func test_b40_blood_enemies_load_and_build() -> void:
	assert_eq(LYMPH.id, &"lymph_node")
	assert_eq(PRION.id, &"prion")
	for def: EnemyDef in [LYMPH, PRION]:
		assert_false(def.display_name.is_empty(), "%s names itself" % def.id)
		assert_false(def.sprite_key.is_empty(), "%s names a sprite key" % def.id)
		assert_gt(def.points, 0, "%s scores" % def.id)
		assert_null(def.death_pattern, "%s has no death volley" % def.id)

	assert_almost_eq(LYMPH.hp, 3.0 * DART.hp, 0.001, "the lymph node has about 3 darts' hp")
	assert_almost_eq(PRION.hp, DART.hp, 0.001, "a prion has about a dart's hp")

	assert_eq(LYMPH.patterns, [LYMPH_BURST], "the lymph node carries the ring burst")
	assert_eq(LYMPH.move.kind, MoveDef.Kind.HOVER, "the node holds a slow hover")
	assert_lt(absf(LYMPH.move.velocity.x), 200.0, "the node creeps into place")
	assert_gt(LYMPH.size.x, DART.size.x, "a node is a swollen body")
	assert_gt(LYMPH.size.y, DART.size.y, "a node is a swollen body")

	assert_true(PRION.patterns.is_empty(), "the prion carries no bullets")
	assert_eq(PRION.move.kind, MoveDef.Kind.SINE, "the prion drifts on a sine")
	assert_gt(PRION.move.amplitude, 0.0, "the drift has real height")
	assert_lt(PRION.move.frequency, 3.0, "the sine is gentle")
	assert_lt(PRION.move.velocity.x, DART.move.velocity.x, "a prion is faster than a dart")
	assert_lt(PRION.size.x, DART.size.x, "a prion is a small shard")
	assert_lt(PRION.size.y, DART.size.y, "a prion is a small shard")

	var lymph := _lymph()
	var prion := _prion()
	for e: Entity in [lymph, prion]:
		assert_eq(e.team, Entity.Team.ENEMY)
		assert_not_null(e.health(), "%s has health" % e.entity_id)
		assert_not_null(e.get_component(Hitbox), "%s has a hitbox" % e.entity_id)
		assert_not_null(e.get_component(Mover), "%s moves" % e.entity_id)
		assert_not_null(e.get_component(SkinnedSprite), "%s draws a sprite" % e.entity_id)
	assert_not_null(lymph.get_component(Emitter), "the lymph node fires its ring")
	assert_null(prion.get_component(Emitter), "a bulletless prion has no emitter")

	assert_eq(lymph.entity_id, &"lymph_node")
	assert_eq(prion.entity_id, &"prion")
	assert_almost_eq(lymph.health().max_hp, LYMPH.hp, 0.001)
	assert_almost_eq(prion.health().max_hp, PRION.hp, 0.001)
	var lymph_hitbox := lymph.get_component(Hitbox) as Hitbox
	var prion_hitbox := prion.get_component(Hitbox) as Hitbox
	assert_almost_eq(lymph_hitbox.radius, LYMPH.hitbox_radius, 0.001)
	assert_almost_eq(prion_hitbox.radius, PRION.hitbox_radius, 0.001)


func test_lymph_node_fires_a_ring_burst() -> void:
	assert_eq(LYMPH_BURST.id, &"lymph_burst")
	assert_eq(LYMPH_BURST.shape, PatternDef.Shape.RING, "the burst is a full ring")
	assert_eq(LYMPH_BURST.count, 8, "eight bullets cover the ring")
	assert_lt(LYMPH_BURST.speed, 140.0, "the ring is slow")
	assert_not_null(LYMPH_BURST.bullet, "the burst names its bullet")

	var node := _lymph()
	var emitter := node.get_component(Emitter) as Emitter
	assert_not_null(emitter, "the lymph node has an Emitter")
	assert_almost_eq(emitter.interval, LYMPH.fire_interval, 0.001)

	for i in int(ceil((LYMPH.fire_delay + 1.0) / DT)):
		node.tick(DT, _world)
		if emitter.shots_fired > 0:
			break
	assert_eq(emitter.shots_fired, 1, "the node bursts once after its delay")
	assert_almost_eq(node.position.x, LYMPH.move.stop_x, 8.0,
		"it has settled at its hover point when it bursts")
	assert_eq(_field.count(BulletField.Team.ENEMY), LYMPH_BURST.count,
		"the burst is an eight-bullet ring")

	var pool := _field.pools[BulletField.Team.ENEMY]
	var base := _angle(pool, 0)
	for i in LYMPH_BURST.count:
		assert_almost_eq(pool.vel[i].length(), LYMPH_BURST.speed, 1.0,
			"ring bullet %d keeps its speed" % i)
		assert_almost_eq(fposmod(_angle(pool, i) - base, 360.0),
			360.0 * i / LYMPH_BURST.count, 0.5,
			"ring bullet %d keeps its even spacing" % i)

	var spawned_before := _field.count(BulletField.Team.ENEMY)
	for i in int(ceil((LYMPH.fire_interval + 0.5) / DT)):
		node.tick(DT, _world)
		if emitter.shots_fired > 1:
			break
	assert_eq(emitter.shots_fired, 2, "the node bursts again on its interval")
	assert_eq(_field.count(BulletField.Team.ENEMY) - spawned_before, LYMPH_BURST.count,
		"the second burst is another eight bullets")
	assert_lt(absf(node.position.x - LYMPH.move.stop_x), 8.0,
		"the node stays parked between bursts")
	assert_lt(absf(node.position.y - 360.0), LYMPH.move.amplitude + 0.5,
		"its hover only wobbles a little")


func test_prions_drift_in_pairs() -> void:
	assert_true(PRION.patterns.is_empty(), "prions never fire")
	assert_null(PRION.scene, "a prion is composed from data")

	var pair: Array[Entity] = [
		_prion(Vector2(1100, 300)),
		_prion(Vector2(1100, 300 + PAIR_GAP)),
	]
	var start_x := pair[0].position.x
	var start_y: Array[float] = [pair[0].position.y, pair[1].position.y]
	var max_drift: Array[float] = [0.0, 0.0]

	for i in 180:
		for e in pair:
			e.tick(DT, _world)
		for j in pair.size():
			max_drift[j] = maxf(max_drift[j], absf(pair[j].position.y - start_y[j]))

	for i in pair.size():
		assert_almost_eq(pair[i].position.x, start_x + PRION.move.velocity.x * 180.0 * DT, 0.5,
			"prion %d flies left at the data speed" % i)
		assert_gt(max_drift[i], 1.0, "prion %d weaves off its baseline" % i)
		assert_lt(max_drift[i], PRION.move.amplitude + 0.5,
			"prion %d keeps the gentle amplitude" % i)
	assert_almost_eq(pair[0].position.x, pair[1].position.x, 0.01,
		"the pair shares one lane speed")
	assert_almost_eq(pair[1].position.y - pair[0].position.y, PAIR_GAP, 0.1,
		"the pair keeps its loose spacing")
	assert_gt(pair[1].position.y - pair[0].position.y, 24.0, "the shards are not stacked")
	assert_eq(_field.count(BulletField.Team.ENEMY), 0, "prions never fire")
