extends GutTest
## WIRE-L4BG contract tests: level 4's normal (non-boss) parallax runs four
## bespoke Cel Shock layers from assets/level4/backgrounds, back to front, and
## each key resolves through the level's art set to a full 1920x1080 texture.
## The boss backdrop set stays on the shared level 1 boss keys.

const LEVEL_ID := &"level_4"
const EXPECTED_KEYS: Array[String] = ["bg_l4a_sky", "bg_l4a_far", "bg_l4a_mid", "bg_l4a_near"]
const EXPECTED_PLACEHOLDERS: Array[String] = ["bg_layer_0", "bg_layer_1", "bg_layer_2"]
const BOSS_KEYS: Array[String] = ["bg_l1b_far", "bg_l1b_mid", "bg_l1b_near"]
const LAYER_WIDTH := 1920
const LAYER_HEIGHT := 1080


func before_each() -> void:
	SkinLibrary.select(SkinLibrary.LEVEL_STYLE)
	LevelLibrary.activate(LevelLibrary.by_id(LEVEL_ID))


func after_each() -> void:
	SkinLibrary.select(SkinLibrary.LEVEL_STYLE)
	LevelLibrary.reset()


func _layer_keys(layers: Array[BackgroundLayerDef]) -> Array[String]:
	var keys: Array[String] = []
	for layer in layers:
		keys.append(layer.key)
	return keys


func test_level4_uses_four_bespoke_layers() -> void:
	var level := LevelLibrary.by_id(LEVEL_ID)
	assert_not_null(level, "level_4 is loaded by LevelLibrary")
	if level == null:
		return
	assert_eq(level.backgrounds.size(), EXPECTED_KEYS.size(),
		"level 4 draws four tiled parallax layers")
	assert_eq(_layer_keys(level.backgrounds), EXPECTED_KEYS,
		"layers run sky, far, mid, near back to front")
	for i in mini(EXPECTED_PLACEHOLDERS.size(), level.backgrounds.size()):
		assert_eq(level.backgrounds[i].placeholder, EXPECTED_PLACEHOLDERS[i],
			"layer %d keeps its generated placeholder fallback" % i)
	assert_false(level.backgrounds[EXPECTED_KEYS.size() - 1].placeholder.is_empty(),
		"the near layer still declares a placeholder id")


func test_level4_layer_keys_resolve_to_textures() -> void:
	var level := LevelLibrary.by_id(LEVEL_ID)
	assert_not_null(level, "level_4 is loaded by LevelLibrary")
	if level == null:
		return
	var art := level.art
	assert_not_null(art, "level 4 has an art set")
	if art == null:
		return
	for key in EXPECTED_KEYS:
		var entry := art.lookup(key)
		assert_false(entry.is_empty(), "%s resolves through the level art set" % key)
		if entry.is_empty():
			continue
		assert_eq(int(entry.get("frames", 0)), 1, "%s is a static backdrop" % key)
		var texture: Texture2D = entry.get("texture") as Texture2D
		assert_not_null(texture, "%s carries a texture" % key)
		if texture == null:
			continue
		assert_eq(texture.get_width(), LAYER_WIDTH, "%s is 1920 px wide" % key)
		assert_eq(texture.get_height(), LAYER_HEIGHT, "%s is 1080 px tall" % key)
		assert_string_contains(String(entry.get("path", "")), key,
			"%s resolves to its own level 4 PNG" % key)


func test_level4_layer_speeds_increase_front_to_back() -> void:
	var level := LevelLibrary.by_id(LEVEL_ID)
	assert_not_null(level, "level_4 is loaded by LevelLibrary")
	if level == null:
		return
	var previous_speed := 0.0
	for i in level.backgrounds.size():
		var layer := level.backgrounds[i]
		assert_not_null(layer, "background layer %d exists" % i)
		if layer == null:
			continue
		assert_gt(layer.speed, previous_speed,
			"layer %d scrolls faster than the layer behind it" % i)
		previous_speed = layer.speed


func test_level4_boss_backgrounds_unchanged() -> void:
	var level := LevelLibrary.by_id(LEVEL_ID)
	assert_not_null(level, "level_4 is loaded by LevelLibrary")
	if level == null:
		return
	assert_eq(_layer_keys(level.boss_backgrounds), BOSS_KEYS,
		"the boss backdrop keeps the shared level 1 boss keys")
