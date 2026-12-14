extends GutTest
## FIX-L3BG: resolving bg_l3a_* for level 3 yields the Crimson Vein PNGs in
## assets/level3/backgrounds, not the level1_keys alias (bg_l1a_*) and not the
## neon_synthwave fallback. While the level 3 track plays, those tiles stay
## on screen. Level 5 has the same track-covers-tiles bug and is fixed the
## same way. Level 2 already resolves to its own art (no track). Levels 1
## and 4 still let the track replace the tiles.


const L3_KEYS: Array[String] = ["bg_l3a_sky", "bg_l3a_far", "bg_l3a_mid", "bg_l3a_near"]
const L2_KEYS: Array[String] = ["bg_l2a_sky", "bg_l2a_far", "bg_l2a_mid", "bg_l2a_near"]
const L5_KEYS: Array[String] = ["bg_l5a_sky", "bg_l5a_far", "bg_l5a_mid", "bg_l5a_near"]


func before_each() -> void:
	LevelLibrary.reset()
	SkinLibrary.select(SkinLibrary.LEVEL_STYLE)


func after_each() -> void:
	LevelLibrary.reset()
	SkinLibrary.select(SkinLibrary.LEVEL_STYLE)


func test_bg_l3a_resolves_to_level3_backgrounds_not_neon() -> void:
	var level := LevelLibrary.by_id(&"level_3")
	assert_not_null(level, "level_3 loads")
	if level == null:
		return
	LevelLibrary.activate(level)
	var art := level.art
	assert_not_null(art, "level_3 has an art set")
	if art == null or art.key_map == null:
		return
	for key in L3_KEYS:
		var stems := art.key_map.candidates(key)
		assert_eq(stems[0], key, "%s is tried before its alias" % key)
		assert_true(stems.has(key.replace("bg_l3a_", "bg_l1a_")),
			"%s still lists the level 1 alias as a later candidate" % key)
		_assert_own_backdrop(art.lookup(key), key, "assets/level3/backgrounds/")
		_assert_own_backdrop(SkinLibrary.lookup(key), key, "assets/level3/backgrounds/")


func test_level3_track_shows_the_crimson_vein_tiles() -> void:
	var level := _level(&"level_3")
	if level == null or level.track == null:
		return
	assert_true(level.track.keep_tiled_backdrop, "level 3 keeps its painted backdrop")
	var backdrop := _backdrop(level)
	assert_eq(backdrop.visible_layer_count(), L3_KEYS.size(),
		"the four Crimson Vein layers stay visible under the track")
	_assert_visible_keys(backdrop, L3_KEYS, "assets/level3/backgrounds/")
	_assert_track_parallax_hidden(backdrop)


func test_level2_backdrop_resolves_to_its_own_art() -> void:
	var level := _level(&"level_2")
	if level == null:
		return
	assert_null(level.track, "level 2 has no track to cover the tiles")
	for key in L2_KEYS:
		_assert_own_backdrop(level.art.lookup(key), key, "assets/level2/backgrounds/")
		_assert_own_backdrop(SkinLibrary.lookup(key), key, "assets/level2/backgrounds/")
	var backdrop := _backdrop(level)
	assert_eq(backdrop.visible_layer_count(), L2_KEYS.size(), "level 2 draws its four tiles")
	_assert_visible_keys(backdrop, L2_KEYS, "assets/level2/backgrounds/")


func test_level5_track_shows_the_hive_forge_tiles() -> void:
	var level := _level(&"level_5")
	if level == null or level.track == null:
		return
	assert_true(level.track.keep_tiled_backdrop, "level 5 keeps its painted backdrop")
	for key in L5_KEYS:
		var stems := level.art.key_map.candidates(key)
		assert_eq(stems[0], key, "%s is tried before its alias" % key)
		_assert_own_backdrop(SkinLibrary.lookup(key), key, "assets/level5/backgrounds/")
	var backdrop := _backdrop(level)
	assert_eq(backdrop.visible_layer_count(), L5_KEYS.size(),
		"the four Hive Forge layers stay visible under the track")
	_assert_visible_keys(backdrop, L5_KEYS, "assets/level5/backgrounds/")
	_assert_track_parallax_hidden(backdrop)


func test_level1_and_level4_tracks_still_replace_the_tiles() -> void:
	for id in [&"level_1", &"level_4"]:
		var level := _level(id)
		if level == null or level.track == null:
			continue
		assert_false(level.track.keep_tiled_backdrop, "%s track still owns the backdrop" % id)
		var backdrop := _backdrop(level)
		assert_eq(backdrop.visible_layer_count(), 0,
			"%s track still replaces the tiled layers" % id)


func _level(id: StringName) -> LevelDef:
	var level := LevelLibrary.by_id(id)
	assert_not_null(level, "%s loads" % id)
	if level != null:
		LevelLibrary.activate(level)
	return level


func _backdrop(level: LevelDef) -> ParallaxBackdrop:
	var backdrop := ParallaxBackdrop.new()
	add_child_autofree(backdrop)
	var runtime: TrackRuntime = null
	if level.track != null:
		runtime = TrackRuntime.new(level.track, level.stage.scroll_speed)
	backdrop.setup(level.stage, runtime)
	return backdrop


func _assert_own_backdrop(entry: Dictionary, key: String, dir_path: String) -> void:
	assert_false(entry.is_empty(), "%s resolves to a texture" % key)
	if entry.is_empty():
		return
	var path := String(entry.get("path", ""))
	assert_string_contains(path, dir_path + key + ".png", "%s uses its own PNG" % key)
	assert_false(path.contains("level1/"), "%s is not a level 1 texture" % key)
	assert_false(path.contains("bg_l1a_"), "%s did not follow the level 1 alias" % key)
	assert_false(path.contains("neon"), "%s is not the neon fallback" % key)
	assert_false(path.contains("auditions"), "%s is not an audition fallback" % key)
	var texture := entry.get("texture") as Texture2D
	assert_not_null(texture, "%s has a texture" % key)
	if texture != null:
		assert_eq(texture.get_width(), 1920, "%s is 1920 wide" % key)
		assert_eq(texture.get_height(), 1080, "%s is 1080 tall" % key)


func _assert_visible_keys(backdrop: ParallaxBackdrop, keys: Array[String], dir_path: String) -> void:
	for i in keys.size():
		var sprite := backdrop._sprites[i] as Sprite2D
		assert_true(backdrop.layers[i].visible, "%s is drawn" % keys[i])
		assert_not_null(sprite.texture, "%s has a sprite texture" % keys[i])
		if sprite.texture == null:
			continue
		assert_string_contains(sprite.texture.resource_path, dir_path + keys[i] + ".png",
			"%s sprite is the painted layer" % keys[i])


func _assert_track_parallax_hidden(backdrop: ParallaxBackdrop) -> void:
	var streamer := backdrop.streamer
	assert_not_null(streamer, "the track is still playing")
	if streamer == null:
		return
	for layer_name in streamer.track.layer_names():
		var loop := streamer.loop_layer(layer_name)
		if loop != null:
			assert_false(loop.visible, "%s loop is not drawn over the painting" % layer_name)
		var root := streamer.get_node_or_null("Layer_%s" % layer_name) as Node2D
		if root != null:
			assert_false(root.visible, "%s strips are not drawn over the painting" % layer_name)
	var terrain := streamer.get_node_or_null("Terrain") as Node2D
	assert_not_null(terrain, "set pieces still have a home")
	if terrain != null:
		assert_true(terrain.visible, "set pieces stay visible over the painting")
