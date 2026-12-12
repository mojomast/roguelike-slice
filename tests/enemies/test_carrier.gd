extends GutTest
## ENM-1: the carrier releases darts through a Spawner component, capped by
## spawn_max and stopped when the carrier dies.

const CARRIER: EnemyDef = preload("res://data/enemies/carrier.tres")
const DT := 1.0 / 60.0

var _spawned: Array[Entity] = []


func before_each() -> void:
	_spawned.clear()


func _world() -> WorldContext:
	var world := WorldContext.new()
	world.rng = SeededRng.new(1)
	world.player_pos = Vector2(200, 360)
	return world


func _carrier(def: EnemyDef = CARRIER) -> Entity:
	var e := EnemyFactory.build(def, Vector2(900, 300))
	add_child_autofree(e)
	return e


func _spawn_through_handler(spawner: Spawner) -> void:
	spawner.spawn_handler = func(def: EnemyDef, at: Vector2, _mirror: bool) -> Entity:
		var child := EnemyFactory.build(def, at)
		add_child_autofree(child)
		_spawned.append(child)
		return child


func _ticks(spawner: Spawner, world: WorldContext, count: int) -> void:
	for i in count:
		spawner.tick(DT, world)


func test_carrier_releases_darts_on_interval() -> void:
	assert_eq(CARRIER.spawn_id, &"dart")
	assert_eq(CARRIER.spawn_max, 4)
	assert_almost_eq(CARRIER.hp, 30.0, 0.001)
	assert_not_null(CARRIER.drop, "the carrier always drops a capsule")
	assert_almost_eq(CARRIER.drop.chance, 1.0, 0.001)

	var carrier := _carrier()
	var spawner := carrier.get_component(Spawner) as Spawner
	assert_not_null(spawner, "carrier carries a Spawner")
	assert_eq(spawner.enemy_id, &"dart")
	assert_almost_eq(spawner.interval, CARRIER.spawn_interval, 0.001)

	_spawn_through_handler(spawner)
	var world := _world()
	var interval_ticks := int(round(CARRIER.spawn_interval / DT))
	for i in interval_ticks - 1:
		spawner.tick(DT, world)
	assert_eq(_spawned.size(), 0, "nothing before the interval elapses")
	spawner.tick(DT, world)
	assert_eq(_spawned.size(), 1, "one release when the interval elapses")
	assert_eq(_spawned[0].entity_id, &"dart")

	_ticks(spawner, world, interval_ticks)
	assert_eq(_spawned.size(), 2, "the next interval releases another dart")


func test_spawner_respects_max_alive() -> void:
	var carrier := _carrier()
	var spawner := carrier.get_component(Spawner) as Spawner
	spawner.max_alive = 2
	spawner.interval = 0.1
	_spawn_through_handler(spawner)
	var world := _world()
	_ticks(spawner, world, 120)
	assert_eq(_spawned.size(), 2, "never more live children than max_alive")
	assert_eq(spawner.alive_count(), 2)


func test_spawner_stops_when_carrier_dies() -> void:
	var carrier := _carrier()
	var spawner := carrier.get_component(Spawner) as Spawner
	spawner.max_alive = 99
	spawner.interval = 0.1
	_spawn_through_handler(spawner)
	var world := _world()
	_ticks(spawner, world, 30)
	var before := _spawned.size()
	assert_gt(before, 0, "the carrier was releasing darts")

	carrier.health().damage(carrier.health().max_hp)
	_ticks(spawner, world, 120)
	assert_eq(_spawned.size(), before, "a dead carrier stops releasing")

	carrier.dead = true
	spawner.release(world)
	assert_eq(_spawned.size(), before, "neither path spawns after death")


func test_factory_skips_spawner_without_spawn_id() -> void:
	var def := EnemyDef.new()
	def.id = &"no_spawn"
	def.move = MoveDef.new()
	var plain := EnemyFactory.build(def, Vector2.ZERO)
	add_child_autofree(plain)
	assert_null(plain.get_component(Spawner), "no spawn_id, no Spawner")

	def.spawn_id = &"dart"
	def.spawn_interval = 1.0
	def.spawn_max = 2
	var spawned := EnemyFactory.build(def, Vector2.ZERO)
	add_child_autofree(spawned)
	var spawner := spawned.get_component(Spawner) as Spawner
	assert_not_null(spawner, "spawn_id adds a Spawner")
	assert_eq(spawner.enemy_id, &"dart")
	assert_almost_eq(spawner.interval, 1.0, 0.001)
	assert_eq(spawner.max_alive, 2)
