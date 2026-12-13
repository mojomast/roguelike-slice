extends GutTest
## Level backgrounds are data: BackgroundLayerDef lists under each
## data/levels/*.tres, drawn back to front. This guards the shipped layers
## before the camera scrolls them: each names a real texture key, moves at a
## finite positive speed (none declares itself static today), and keeps
## foreground layers after the background ones.
##
## BackgroundLayerDef has no "static" flag; a zero speed would mean a frozen
## layer that no renderer skips deliberately, so every referenced layer must
## scroll.

const MAX_SPEED := 5000.0


func after_each() -> void:
	LevelLibrary.reset()


func test_background_layers_have_valid_speed_and_keys() -> void:
	var checked := 0
	for level: LevelDef in LevelLibrary.all():
		for layers: Array[BackgroundLayerDef] in [level.backgrounds, level.boss_backgrounds]:
			for i in layers.size():
				var layer := layers[i]
				assert_not_null(layer, "%s background %d is present" % [level.id, i])
				if layer == null:
					continue
				checked += 1
				var context := "%s background %d" % [level.id, i]
				assert_false(layer.key.is_empty(), "%s names a texture key" % context)
				assert_false(layer.placeholder.is_empty(),
					"%s names a placeholder layer" % context)
				assert_true(is_finite(layer.speed),
					"%s speed is finite" % context)
				assert_gt(layer.speed, 0.0,
					"%s scrolls at a positive speed" % context)
				assert_lte(layer.speed, MAX_SPEED,
					"%s speed %.1f stays sane" % [context, layer.speed])
				assert_between(layer.tint.a, 0.0, 1.0,
					"%s tint alpha is in range" % context)
	assert_gt(checked, 0, "shipped levels reference background layers")


func test_background_layers_have_valid_z_order() -> void:
	for level: LevelDef in LevelLibrary.all():
		_assert_front_layers_last(level, level.backgrounds, "backgrounds")
		_assert_front_layers_last(level, level.boss_backgrounds, "boss backgrounds")


func _assert_front_layers_last(level: LevelDef,
		layers: Array[BackgroundLayerDef], label: String) -> void:
	var seen_front := false
	var front_count := 0
	for i in layers.size():
		var layer := layers[i]
		if layer == null:
			continue
		if layer.front:
			seen_front = true
			front_count += 1
		else:
			assert_false(seen_front,
				"%s %s %d draws behind an earlier foreground layer"
					% [level.id, label, i])
	assert_lte(front_count, 1,
		"%s %s keeps at most one foreground layer" % [level.id, label])
