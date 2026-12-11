extends GutTest


func test_every_enemy_def_builds_a_composed_entity() -> void:
	var defs := ResourceDirectory.load_all("res://data/enemies")
	assert_gte(defs.size(), 4)
	for def: EnemyDef in defs:
		var e := EnemyFactory.build(def, Vector2(900, 300))
		add_child_autofree(e)
		assert_eq(e.def, def)
		assert_not_null(e.get_component(Health), "%s health" % def.id)
		assert_not_null(e.get_component(Hitbox), "%s hitbox" % def.id)
		assert_not_null(e.get_component(Mover), "%s mover" % def.id)
		assert_almost_eq(e.health().max_hp, def.hp, 0.001)
		if not def.patterns.is_empty():
			assert_not_null(e.get_component(Emitter), "%s emitter" % def.id)


func test_enemy_vfx_ids_exist() -> void:
	for def: EnemyDef in ResourceDirectory.load_all("res://data/enemies"):
		assert_true(VFX.has_def(def.death_vfx), "%s death vfx" % def.id)
		assert_true(VFX.has_def(def.hit_vfx), "%s hit vfx" % def.id)
