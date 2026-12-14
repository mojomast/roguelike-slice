extends GutTest

const TEST_SEED := 424242
const STEP := 1.0 / 60.0


func before_each() -> void:
	SkinLibrary.select(SkinLibrary.LEVEL_STYLE)
	LevelLibrary.reset()


func after_each() -> void:
	SkinLibrary.select(SkinLibrary.LEVEL_STYLE)
	LevelLibrary.reset()


func _drift(art: SkinDef, seed_value: int, count: int) -> AmbientDrift:
	var drift: AmbientDrift = add_child_autofree(AmbientDrift.new())
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value
	drift.setup(art.lookup, rng, count)
	drift.set_process(false)
	return drift


func _ambient_nodes(backdrop: ParallaxBackdrop) -> Array[AmbientDrift]:
	var found: Array[AmbientDrift] = []
	for child in backdrop.get_children():
		if child is AmbientDrift:
			found.append(child as AmbientDrift)
	return found


func test_ambient_keys_resolve_for_every_level() -> void:
	for level_number in range(1, 6):
		var level := LevelLibrary.by_id(StringName("level_%d" % level_number))
		assert_not_null(level, "level_%d loads" % level_number)
		if level == null:
			continue
		for key: String in AmbientDrift.KEYS:
			var entry := AmbientDrift.resolve(level.art.lookup, key)
			assert_false(entry.is_empty(), "%s resolves %s" % [level.id, key])
			if entry.is_empty():
				continue
			assert_true(entry.get("texture") is Texture2D, "%s has a texture" % key)
			assert_eq(int(entry.get("frames", 0)), AmbientDrift.FRAME_COUNT,
				"%s %s has eight frames" % [level.id, key])
			assert_eq(entry.get("frame_size"), Vector2(32.0, 32.0),
				"%s %s has 32x32 frames" % [level.id, key])
			assert_string_contains(String(entry.get("path", "")),
				"assets/level%d/ambient/" % level_number,
				"%s %s comes from its own level" % [level.id, key])


func test_drift_spawns_seeded_pool() -> void:
	var art := LevelLibrary.by_id(&"level_1").art as SkinDef
	var first := _drift(art, TEST_SEED, 18)
	var second := _drift(art, TEST_SEED, 18)
	assert_eq(first.pool_size(), 18, "the requested pool size is respected")
	assert_eq(second.pool_size(), first.pool_size())
	for i in first.pool_size():
		var a := first.sprites[i]
		var b := second.sprites[i]
		assert_eq(a.position, b.position, "same seed, same position %d" % i)
		assert_eq(String(a.get_meta(&"ambient_key")), String(b.get_meta(&"ambient_key")),
			"same seed, same key %d" % i)
		assert_eq(a.frame, b.frame, "same seed, same start frame %d" % i)
		assert_eq(a.scale, b.scale, "same seed, same scale %d" % i)
	var disabled := _drift(art, TEST_SEED, 0)
	assert_eq(disabled.pool_size(), 0, "zero disables the pool")
	assert_eq(disabled.get_child_count(), 0, "zero leaves no sprites")


func test_drift_moves_left_and_wraps() -> void:
	var art := LevelLibrary.by_id(&"level_2").art as SkinDef
	var drift := _drift(art, TEST_SEED, 18)
	var initial_x := PackedFloat32Array()
	for i in drift.pool_size():
		drift.sprites[i].position.x = 640.0 + i * 4.0
		initial_x.append(drift.sprites[i].position.x)
	for step in 60:
		drift.advance(STEP)
	for i in drift.pool_size():
		assert_lt(drift.sprites[i].position.x, initial_x[i], "sprite %d drifts left" % i)
		assert_eq(int(drift.sprites[i].get_meta(&"wrap_count")), 0,
			"sprite %d has not wrapped yet" % i)
	for sprite in drift.sprites:
		sprite.position.x = -AmbientDrift.EDGE_MARGIN - 0.25
	drift.advance(STEP)
	for i in drift.pool_size():
		var wrapped := drift.sprites[i]
		assert_gt(wrapped.position.x, AmbientDrift.VIEW_SIZE.x,
			"sprite %d re-enters from the right" % i)
		assert_eq(int(wrapped.get_meta(&"wrap_count")), 1, "sprite %d wraps once" % i)
	var previous_frame := drift.sprites[0].frame
	drift.advance(1.0 / AmbientDrift.ANIMATION_FPS)
	assert_eq(drift.sprites[0].frame, posmod(previous_frame + 1, AmbientDrift.FRAME_COUNT),
		"the eight-frame strip advances at eight frames per second")


func test_drift_skips_missing_keys() -> void:
	var empty_art := SkinDef.new()
	empty_art.root_dir = "user://ambient_drift_no_art"
	var empty := _drift(empty_art, TEST_SEED, 18)
	assert_eq(empty.pool_size(), 0, "an art set without ambient keys spawns nothing")
	assert_eq(empty.get_child_count(), 0, "missing keys create no sprite nodes")
	empty.advance(1.0)
	var full_art := LevelLibrary.by_id(&"level_1").art as SkinDef
	var only_a := func(key: String) -> Dictionary:
		return AmbientDrift.resolve(full_art.lookup, key) if key == AmbientDrift.KEYS[0] else {}
	var partial: AmbientDrift = add_child_autofree(AmbientDrift.new())
	var rng := RandomNumberGenerator.new()
	rng.seed = TEST_SEED
	partial.setup(only_a, rng, 6)
	partial.set_process(false)
	assert_eq(partial.pool_size(), 6, "resolved keys still spawn when others are absent")
	for sprite in partial.sprites:
		assert_eq(String(sprite.get_meta(&"ambient_key")), AmbientDrift.KEYS[0],
			"missing weighted keys are skipped")


func test_backdrop_builds_ambient_layer() -> void:
	var level := LevelLibrary.by_id(&"level_2")
	assert_not_null(level)
	LevelLibrary.activate(level)
	var backdrop: ParallaxBackdrop = add_child_autofree(ParallaxBackdrop.new())
	backdrop.setup(level.stage)
	var ambient_nodes := _ambient_nodes(backdrop)
	assert_eq(ambient_nodes.size(), 1, "the real backdrop has one AmbientDrift")
	assert_not_null(backdrop.ambient)
	assert_eq(backdrop.ambient.pool_size(), level.ambient_count,
		"LevelDef.ambient_count drives the pool")
	assert_eq(level.ambient_count, 18, "levels default to 18 ambient sprites")
	assert_gt(backdrop.ambient.z_index, backdrop.layers[0].z_index,
		"ambient draws in front of the far background")
	assert_lt(backdrop.ambient.z_index, 0, "ambient draws behind gameplay entities")
	var old_sprites := backdrop.ambient.sprites.duplicate()
	LevelLibrary.activate(level)
	assert_eq(_ambient_nodes(backdrop).size(), 1, "level changes do not duplicate the layer")
	assert_eq(backdrop.ambient.pool_size(), level.ambient_count)
	assert_ne(old_sprites[0], backdrop.ambient.sprites[0], "level activation rebuilds the pool")
