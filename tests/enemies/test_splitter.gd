extends GutTest
## ENM-5: a Splitter is an ordinary EnemyDef plus an optional death_spawn.
## The DeathSpawn component releases fanned child enemies through the world
## path Spawner uses; enemies without the field keep their old component set.

const SPLITTER: EnemyDef = preload("res://data/enemies/splitter.tres")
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


func _splitter() -> Entity:
	var e := EnemyFactory.build(SPLITTER, Vector2(900, 300))
	add_child_autofree(e)
	return e


func _child_names(e: Entity) -> Array[String]:
	var names: Array[String] = []
	for c in e.get_children():
		names.append(String(c.name))
	return names


func test_splitter_spawns_children_on_death() -> void:
	var splitter := _splitter()
	var death_spawn := splitter.get_component(DeathSpawn) as DeathSpawn
	assert_not_null(death_spawn, "the splitter carries a DeathSpawn")
	assert_eq(death_spawn.child_def, DART)
	assert_eq(death_spawn.count, 3)
	assert_almost_eq(death_spawn.spread, 24.0, 0.001)

	splitter.tick(DT, world)
	assert_eq(root.get_child_count(), 0, "nothing spawns before death")
	var death_at := splitter.global_position

	assert_true(splitter.health().damage(splitter.health().max_hp), "the splitter died")
	assert_eq(root.get_child_count(), 3, "death releases three children")
	assert_eq(world.enemies.size(), 3, "children register with the world")
	assert_true(death_spawn.done, "the component reports finished")
	for child in world.enemies:
		assert_eq(child.entity_id, &"dart", "children use the data def")
		assert_null(child.get_component(DeathSpawn), "a dart child never splits again")

	var ys: Array[float] = []
	for child in world.enemies:
		ys.append(child.global_position.y)
	ys.sort()
	assert_almost_eq(ys[0], death_at.y - 24.0, 0.001, "first child fans above the death point")
	assert_almost_eq(ys[1], death_at.y, 0.001, "middle child stays on the death point")
	assert_almost_eq(ys[2], death_at.y + 24.0, 0.001, "last child fans below the death point")
	for child in world.enemies:
		assert_almost_eq(child.global_position.x, death_at.x, 0.001)

	splitter.health().damage(1.0)
	assert_eq(root.get_child_count(), 3, "the split never fires twice")


func test_enemies_without_death_spawn_unchanged() -> void:
	assert_null(DART.death_spawn)
	assert_eq(DART.death_spawn_count, 0)
	var dart := EnemyFactory.build(DART, Vector2(900, 300))
	add_child_autofree(dart)
	assert_eq(_child_names(dart), ["Sprite", "Health", "Mover", "Hitbox"],
		"a def without death_spawn keeps its component set")
	assert_null(dart.get_component(DeathSpawn), "no death_spawn, no DeathSpawn")

	var carrier: EnemyDef = load("res://data/enemies/carrier.tres")
	assert_null(carrier.death_spawn)
	var c := EnemyFactory.build(carrier, Vector2(900, 300))
	add_child_autofree(c)
	assert_eq(_child_names(c), ["Sprite", "Health", "Mover", "Hitbox", "Drop", "Spawner"],
		"a carrier keeps its exact components")
	assert_null(c.get_component(DeathSpawn))

	for def: EnemyDef in ResourceDirectory.load_all("res://data/enemies"):
		if def.death_spawn != null:
			continue
		var built := EnemyFactory.build(def, Vector2(900, 300))
		add_child_autofree(built)
		assert_null(built.get_component(DeathSpawn), "%s has no DeathSpawn" % def.id)


func test_splitter_def_is_data_driven() -> void:
	assert_eq(SPLITTER.id, &"splitter")
	# Fallback art until enemy_splitter lands; see docs/progress/ENM-5.md.
	assert_eq(SPLITTER.sprite_key, "enemy_mine")
	assert_almost_eq(SPLITTER.hp, 3.0 * DART.hp, 0.001, "about three darts' hp")
	assert_gt(SPLITTER.points, DART.points, "it scores more than a dart")
	assert_true(SPLITTER.patterns.is_empty(), "the splitter has no fire pattern of its own")

	assert_not_null(SPLITTER.move, "the splitter flies straight")
	assert_eq(SPLITTER.move.kind, MoveDef.Kind.LINEAR)
	assert_lt(SPLITTER.move.velocity.x, 0.0, "it flies left")
	assert_gt(SPLITTER.move.velocity.x, DART.move.velocity.x,
		"it is slower than a dart")

	assert_not_null(SPLITTER.death_spawn, "the death spawn lives in data")
	assert_eq(SPLITTER.death_spawn.id, &"dart")
	assert_eq(SPLITTER.death_spawn_count, 3)
	assert_almost_eq(SPLITTER.death_spawn_spread, 24.0, 0.001)

	var splitter := _splitter()
	var death_spawn := splitter.get_component(DeathSpawn) as DeathSpawn
	assert_not_null(death_spawn, "the factory reads death_spawn from data")
	assert_eq(death_spawn.child_def, SPLITTER.death_spawn)
	assert_eq(death_spawn.count, SPLITTER.death_spawn_count)
	assert_almost_eq(death_spawn.spread, SPLITTER.death_spawn_spread, 0.001)
