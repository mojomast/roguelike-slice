extends GutTest
## WIRE-10 contract tests: levels 4 and 5 use the shared boss-backdrop keys,
## resolve them to their own assets/level<N>/boss_bg PNGs, keep those keys
## distinct from track layer names, and scroll more slowly than the track.

const LEVEL_4 := &"level_4"
const LEVEL_5 := &"level_5"
const LAYER_STEMS: Array[String] = ["far", "mid", "near"]


func after_each() -> void:
	SkinLibrary.select(SkinLibrary.LEVEL_STYLE)
	LevelLibrary.reset()


func _track_layer(track: LevelTrackDef, layer_name: StringName) -> SegmentLayerDef:
	for i in track.segments.size():
		for layer in track.layers_of(i):
			if layer.name == layer_name:
				return layer
	return null


func _assert_boss_backdrop(level_id: StringName, art_folder: String) -> void:
	var level := LevelLibrary.by_id(level_id)
	assert_not_null(level, "%s is loaded by LevelLibrary" % level_id)
	if level == null:
		return
	assert_eq(level.boss_backgrounds.size(), 3, "%s has exactly three boss backgrounds" % level_id)
	assert_eq(level.validate(), PackedStringArray(), "%s validates with its boss backgrounds" % level_id)
	assert_not_null(level.track, "%s has a track" % level_id)
	assert_not_null(level.stage, "%s has a stage" % level_id)
	assert_not_null(level.art, "%s has an art set" % level_id)

	var seen := {}
	for i in mini(LAYER_STEMS.size(), level.boss_backgrounds.size()):
		var stem := LAYER_STEMS[i]
		var layer := level.boss_backgrounds[i]
		assert_not_null(layer, "%s boss layer %d exists" % [level_id, i])
		if layer == null:
			continue
		var expected_key := "bg_l1b_%s" % stem
		assert_eq(layer.key, expected_key, "%s boss layer %d uses the shared mapped key" % [level_id, i])
		assert_eq(layer.placeholder, "bg_layer_%d" % i, "%s boss layer %d keeps its fallback placeholder" % [level_id, i])
		assert_false(seen.has(layer.key), "%s boss keys do not repeat" % level_id)
		seen[layer.key] = true
		assert_gt(layer.speed, 0.0, "%s boss layer %s scrolls forward" % [level_id, stem])
		assert_false(layer.front, "%s boss layer %s stays behind the ships" % [level_id, stem])

		if level.track != null and level.stage != null:
			var track_layer := _track_layer(level.track, StringName(stem))
			assert_not_null(track_layer, "%s track has a %s layer" % [level_id, stem])
			if track_layer != null:
				var track_speed := level.stage.scroll_speed * track_layer.factor
				assert_lt(layer.speed, track_speed,
					"%s boss %s scrolls slower than its track layer" % [level_id, stem])

		if level.art != null:
			var entry := level.art.lookup(layer.key)
			assert_false(entry.is_empty(), "%s resolves %s" % [level_id, layer.key])
			if not entry.is_empty():
				assert_string_contains(String(entry.get("path", "")),
					"assets/%s/boss_bg/%s.png" % [art_folder, stem],
					"%s %s resolves to its own boss backdrop PNG" % [level_id, stem])


func test_level_4_has_three_boss_backgrounds() -> void:
	_assert_boss_backdrop(LEVEL_4, "level4")


func test_level_5_has_three_boss_backgrounds() -> void:
	_assert_boss_backdrop(LEVEL_5, "level5")


func test_boss_background_keys_are_distinct_from_track_keys() -> void:
	for level_id in [LEVEL_4, LEVEL_5]:
		var level := LevelLibrary.by_id(level_id)
		assert_not_null(level, "%s is loaded by LevelLibrary" % level_id)
		if level == null or level.track == null:
			continue
		var track_keys := level.track.layer_names()
		for boss_layer in level.boss_backgrounds:
			assert_not_null(boss_layer, "%s boss layer exists" % level_id)
			if boss_layer == null:
				continue
			assert_false(track_keys.has(StringName(boss_layer.key)),
				"%s boss key %s is not a track layer name" % [level_id, boss_layer.key])
			for track_fallback in level.backgrounds:
				assert_ne(boss_layer.key, track_fallback.key,
					"%s boss key %s is distinct from the tiled track-fallback keys" % [level_id, boss_layer.key])
