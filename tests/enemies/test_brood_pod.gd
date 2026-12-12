extends GutTest
## ENM-14: the Brood Pod is a data-only tanky pod that bursts into a wide
## fan of swarmlings when killed. It uses the existing death_spawn exports,
## flies straight and slowly, and carries no bullets of its own.

const BROOD: EnemyDef = preload("res://data/enemies/brood_pod.tres")
const SWARMLING: EnemyDef = preload("res://data/enemies/swarmling.tres")
const DART: EnemyDef = preload("res://data/enemies/dart.tres")
const DT := 1.0 / 60.0

var world: WorldContext
var root: Node2D


func before_each() -> void:
	world = WorldContext.new()
	world.rng = SeededRng.new(1)
	world.player_pos = Vector2(200, 360)
	root = Node2D.new()
	add_child_autofree(root)
	world.spawn_root = root


func _brood() -> Entity:
	var e := EnemyFactory.build(BROOD, Vector2(900, 300))
	add_child_autofree(e)
	return e


func test_brood_pod_loads_and_builds() -> void:
	assert_eq(BROOD.id, &"brood_pod")
	assert_eq(BROOD.display_name, "Brood Pod")
	assert_false(BROOD.sprite_key.is_empty(), "the brood pod names a sprite key")
	assert_almost_eq(BROOD.size.x, 96.0, 0.001, "bulbous body")
	assert_almost_eq(BROOD.size.y, 80.0, 0.001, "bulbous body")
	assert_true(BROOD.patterns.is_empty(), "the brood pod carries no bullets")
	assert_null(BROOD.drop, "the brood pod drops nothing")
	assert_not_null(BROOD.move, "the brood pod moves")
	assert_eq(BROOD.move.kind, MoveDef.Kind.LINEAR, "it flies straight")

	var e := _brood()
	assert_eq(e.def, BROOD)
	assert_eq(e.entity_id, &"brood_pod")
	assert_eq(e.team, Entity.Team.ENEMY)
	assert_eq(e.points, BROOD.points)

	var health := e.get_component(Health) as Health
	assert_not_null(health, "the brood pod has health")
	assert_almost_eq(health.max_hp, BROOD.hp, 0.001)
	var hitbox := e.get_component(Hitbox) as Hitbox
	assert_not_null(hitbox, "the brood pod has a hitbox")
	assert_almost_eq(hitbox.radius, BROOD.hitbox_radius, 0.001)
	assert_not_null(e.get_component(Mover), "the brood pod moves")
	assert_not_null(e.get_component(SkinnedSprite), "the brood pod has a sprite")
	assert_null(e.get_component(Emitter), "a bulletless brood pod has no emitter")
	assert_null(e.get_component(DropOnDeath), "the brood pod drops nothing")


func test_brood_pod_releases_swarmlings_on_death() -> void:
	var brood := _brood()
	var death_spawn := brood.get_component(DeathSpawn) as DeathSpawn
	assert_not_null(death_spawn, "the brood pod carries a DeathSpawn")
	assert_eq(death_spawn.child_def, SWARMLING, "it releases swarmlings")
	assert_eq(death_spawn.count, 6, "six swarmlings per death")
	assert_almost_eq(death_spawn.spread, BROOD.death_spawn_spread, 0.001)

	brood.tick(DT, world)
	assert_eq(root.get_child_count(), 0, "nothing spawns before death")
	var death_at := brood.global_position

	assert_true(brood.health().damage(brood.health().max_hp), "the brood pod died")
	assert_eq(root.get_child_count(), 6, "death releases six children")
	assert_eq(world.enemies.size(), 6, "children register with the world")
	assert_true(death_spawn.done, "the component reports finished")
	for child in world.enemies:
		assert_eq(child.entity_id, &"swarmling", "children use the data def")
		assert_null(child.get_component(DeathSpawn), "a swarmling child never splits")

	var ys: Array[float] = []
	for child in world.enemies:
		ys.append(child.global_position.y)
	ys.sort()
	var half := float(death_spawn.count - 1) * 0.5 * death_spawn.spread
	for slot in death_spawn.count:
		var expected := death_at.y - float(half) + float(slot) * death_spawn.spread
		assert_almost_eq(ys[slot], expected, 0.001, "child %d fans out" % slot)
	for child in world.enemies:
		assert_almost_eq(child.global_position.x, death_at.x, 0.001)

	brood.health().damage(1.0)
	assert_eq(root.get_child_count(), 6, "the burst never fires twice")


func test_brood_pod_is_slow_and_tanky() -> void:
	assert_almost_eq(BROOD.hp, 6.0 * DART.hp, 0.001, "about six darts' hp")
	assert_gt(BROOD.points, DART.points, "it scores more than a dart")
	assert_true(BROOD.points >= 300, "a good score for a tanky pod")

	assert_almost_eq(BROOD.move.velocity.x, -90.0, 0.001, "about -90 px/s")
	assert_lt(BROOD.move.velocity.x, 0.0, "it flies left")
	assert_gt(BROOD.move.velocity.x, DART.move.velocity.x, "it is slower than a dart")
	assert_gt(BROOD.hitbox_radius, DART.hitbox_radius, "a bigger target than a dart")

	var e := _brood()
	var health := e.get_component(Health) as Health
	assert_not_null(health, "the brood pod has health")
	assert_almost_eq(health.max_hp, 6.0, 0.001)
	assert_false(health.damage(1.0), "one shot does not kill it")
	assert_false(health.is_dead, "it survives a single hit")
