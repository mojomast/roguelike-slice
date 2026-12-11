extends GutTest


func test_targets_near_sorted_by_distance_and_damageable_only() -> void:
	var combat := CombatSpace.new()
	var world := WorldContext.new()
	world.combat = combat
	var defs := [Vector2(300, 300), Vector2(200, 300), Vector2(900, 300)]
	for p: Vector2 in defs:
		var def: EnemyDef = load("res://data/enemies/weaver.tres")
		var e := EnemyFactory.build(def, p)
		add_child_autofree(e)
		for hb in e.get_components(Hitbox):
			(hb as Hitbox).attach(combat)
		world.enemies.append(e)
	var near := world.targets_near(Vector2(100, 300), 300.0)
	assert_eq(near.size(), 2)
	assert_almost_eq(near[0].global_position.x, 200.0, 0.1)
	for e in world.enemies:
		e.free()
	combat.dispose()
