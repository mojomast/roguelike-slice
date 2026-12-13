extends GutTest
## WIRE-16 contract tests: level 2 'Iron Lattice' declares its own boss-fight
## backdrop. The three layers live in data/levels/level_2.tres in
## far/mid/near order, and each new bg_l2b_* key resolves through the shared
## level key map to the matching assets/level2/boss_bg PNG (not the generated
## bg_layer_* placeholder).

const LEVEL_PATH := "res://data/levels/level_2.tres"
const KEY_MAP_PATH := "res://data/art/level1_keys.tres"
const ART_ROOT := "res://assets/level2"
const LAYER_STEMS: Array[String] = ["far", "mid", "near"]


func after_each() -> void:
	SkinLibrary.select(SkinLibrary.LEVEL_STYLE)
	LevelLibrary.reset()


func _load_level() -> LevelDef:
	var level := load(LEVEL_PATH) as LevelDef
	assert_not_null(level, "level_2 loads from %s" % LEVEL_PATH)
	return level


func _level_skin() -> SkinDef:
	var skin := SkinDef.new()
	skin.id = "level2_boss_backdrop_test"
	skin.root_dir = ART_ROOT
	skin.key_map = load(KEY_MAP_PATH) as ArtKeyMap
	assert_not_null(skin.key_map, "the shared level key map loads")
	return skin


func test_level2_declares_three_boss_layers() -> void:
	var level := _load_level()
	if level == null:
		return
	assert_eq(level.id, &"level_2", "the resource is level_2")
	assert_eq(level.boss_backgrounds.size(), 3, "level_2 declares three boss layers")

	var expected_keys: Array[String] = ["bg_l2b_far", "bg_l2b_mid", "bg_l2b_near"]
	var previous_speed := 0.0
	for i in mini(level.boss_backgrounds.size(), expected_keys.size()):
		var layer := level.boss_backgrounds[i]
		assert_not_null(layer, "boss layer %d exists" % i)
		if layer == null:
			continue
		assert_eq(layer.key, expected_keys[i], "boss layer %d uses its declared key" % i)
		assert_eq(layer.placeholder, "bg_layer_%d" % i,
			"boss layer %d keeps its generated placeholder" % i)
		assert_gt(layer.speed, previous_speed,
			"boss layer %d scrolls faster than the layer behind it" % i)
		previous_speed = layer.speed
		assert_false(layer.front, "boss layer %d stays behind the ships" % i)
		assert_almost_eq(layer.tint.r, 1.0, 0.1, "boss layer %d tint stays neutral" % i)
		assert_almost_eq(layer.tint.g, 1.0, 0.1, "boss layer %d tint stays neutral" % i)
		assert_almost_eq(layer.tint.b, 1.0, 0.1, "boss layer %d tint stays neutral" % i)


func test_level2_boss_layer_keys_resolve() -> void:
	var level := _load_level()
	if level == null:
		return
	var skin := _level_skin()
	var expected_files: Array[String] = ["far.png", "mid.png", "near.png"]
	for i in mini(level.boss_backgrounds.size(), LAYER_STEMS.size()):
		var layer := level.boss_backgrounds[i]
		assert_not_null(layer, "boss layer %d exists" % i)
		if layer == null:
			continue
		var entry := skin.lookup(layer.key)
		assert_false(entry.is_empty(), "%s resolves to a texture" % layer.key)
		if entry.is_empty():
			continue
		assert_eq(int(entry.get("frames", 0)), 1, "%s is a static backdrop" % layer.key)
		assert_string_contains(String(entry.get("path", "")),
			"assets/level2/boss_bg/%s" % expected_files[i],
			"%s resolves to its own boss backdrop PNG" % layer.key)
		assert_eq(layer.placeholder, "bg_layer_%d" % i,
			"%s keeps its placeholder id, but the real art wins" % layer.key)
