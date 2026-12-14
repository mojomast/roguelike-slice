extends GutTest
## WIRE-L5BG contract tests: level 5's normal (non-boss) parallax uses the four
## bespoke Hive Forge layers in back-to-front order, resolves each bg_l5a_* key
## through the level art set to its own 1920x1080 PNG, scrolls them faster
## toward the camera, and leaves the shared boss backdrops untouched.

const LEVEL_ID := &"level_5"
const LEVEL_PATH := "res://data/levels/level_5.tres"
const ART_ROOT := "res://assets/level5"
const BACKGROUNDS_DIR := "res://assets/level5/backgrounds"
const LAYER_SIZE := Vector2(1920, 1080)
const LAYER_KEYS: Array[String] = ["bg_l5a_sky", "bg_l5a_far", "bg_l5a_mid", "bg_l5a_near"]
const BOSS_KEYS: Array[String] = ["bg_l1b_far", "bg_l1b_mid", "bg_l1b_near"]


func after_each() -> void:
	SkinLibrary.select(SkinLibrary.LEVEL_STYLE)
	LevelLibrary.reset()


func _load_level() -> LevelDef:
	var level := load(LEVEL_PATH) as LevelDef
	assert_not_null(level, "level_5 loads from %s" % LEVEL_PATH)
	return level


func test_level5_uses_four_bespoke_layers() -> void:
	var level := _load_level()
	if level == null:
		return
	assert_eq(level.id, LEVEL_ID, "the resource is level_5")
	assert_eq(level.backgrounds.size(), LAYER_KEYS.size(),
		"level_5 declares four normal parallax layers")
	for i in mini(level.backgrounds.size(), LAYER_KEYS.size()):
		var layer := level.backgrounds[i]
		assert_not_null(layer, "layer %d exists" % i)
		if layer == null:
			continue
		assert_eq(layer.key, LAYER_KEYS[i], "layer %d uses its bespoke Hive Forge key" % i)
		assert_false(layer.placeholder.is_empty(),
			"layer %d keeps a generated placeholder for missing art" % i)
		if i < LAYER_KEYS.size() - 1:
			assert_eq(layer.placeholder, "bg_layer_%d" % i,
				"layer %d maps to the matching placeholder slot" % i)
		assert_false(layer.front, "layer %d stays behind the ships" % i)


func test_level5_layer_keys_resolve_to_textures() -> void:
	var level := _load_level()
	if level == null:
		return
	assert_not_null(level.art, "level_5 has an art set")
	if level.art == null:
		return
	assert_eq(level.art.root_dir, ART_ROOT, "the art set is rooted at assets/level5")
	var keys: Array[String] = []
	for layer in level.backgrounds:
		if layer != null and not keys.has(layer.key):
			keys.append(layer.key)
	for key in LAYER_KEYS:
		assert_true(keys.has(key), "%s is declared by a layer" % key)
		var entry := level.art.lookup(key)
		assert_false(entry.is_empty(), "%s resolves through the level art set" % key)
		if entry.is_empty():
			continue
		assert_eq(int(entry.get("frames", 0)), 1, "%s is a static texture" % key)
		assert_string_contains(String(entry.get("path", "")),
			BACKGROUNDS_DIR + "/" + key + ".png",
			"%s resolves to its own Hive Forge PNG" % key)
		var texture := entry.get("texture") as Texture2D
		assert_not_null(texture, "%s resolves to a texture" % key)
		if texture != null:
			assert_eq(Vector2(texture.get_width(), texture.get_height()), LAYER_SIZE,
				"%s is a real 1920x1080 texture" % key)


func test_level5_layer_speeds_increase_front_to_back() -> void:
	var level := _load_level()
	if level == null:
		return
	var previous_speed := 0.0
	for i in level.backgrounds.size():
		var layer := level.backgrounds[i]
		assert_not_null(layer, "layer %d exists" % i)
		if layer == null:
			continue
		assert_gt(layer.speed, previous_speed,
			"layer %d scrolls faster than the layer behind it" % i)
		previous_speed = layer.speed


func test_level5_boss_backgrounds_unchanged() -> void:
	var level := _load_level()
	if level == null:
		return
	assert_eq(level.boss_backgrounds.size(), BOSS_KEYS.size(),
		"level_5 keeps its three shared boss backdrops")
	for i in mini(level.boss_backgrounds.size(), BOSS_KEYS.size()):
		var layer := level.boss_backgrounds[i]
		assert_not_null(layer, "boss layer %d exists" % i)
		if layer == null:
			continue
		assert_eq(layer.key, BOSS_KEYS[i], "boss layer %d keeps its shared key" % i)
