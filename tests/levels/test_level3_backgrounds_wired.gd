extends GutTest
## WIRE-L3BG contract tests: level 3 'Crimson Vein' wires the bespoke four-layer
## Crimson Vein backdrop (assets/level3/backgrounds/) in place of the generic
## bg_layer_* tiled parallax. Layers run sky/far/mid/near back to front, their
## keys resolve through the level art set, and the boss backdrop is untouched.

const LEVEL_PATH := "res://data/levels/level_3.tres"
const ART_ROOT := "res://assets/level3"
const BG_SUBDIR := "backgrounds"
const EXPECTED_KEYS: Array[String] = [
	"bg_l3a_sky", "bg_l3a_far", "bg_l3a_mid", "bg_l3a_near",
]
const EXPECTED_STEMS: Array[String] = ["sky", "far", "mid", "near"]
const EXPECTED_SPEEDS: Array[float] = [6.0, 14.0, 30.0, 68.0]
const EXPECTED_PLACEHOLDERS: Array[String] = [
	"bg_layer_0", "bg_layer_1", "bg_layer_2", "bg_layer_0",
]
const EXPECTED_BOSS_KEYS: Array[String] = [
	"bg_l1b_far", "bg_l1b_mid", "bg_l1b_near",
]
const TEXTURE_SIZE := Vector2(1920, 1080)


func after_each() -> void:
	SkinLibrary.select(SkinLibrary.LEVEL_STYLE)
	LevelLibrary.reset()


func _load_level() -> LevelDef:
	var level := load(LEVEL_PATH) as LevelDef
	assert_not_null(level, "level_3 loads from %s" % LEVEL_PATH)
	return level


func test_level3_uses_four_bespoke_layers() -> void:
	var level := _load_level()
	if level == null:
		return
	assert_eq(level.id, &"level_3", "the resource is level_3")
	assert_eq(level.backgrounds.size(), EXPECTED_KEYS.size(),
		"level_3 declares four parallax layers")
	for i in mini(level.backgrounds.size(), EXPECTED_KEYS.size()):
		var layer := level.backgrounds[i]
		assert_not_null(layer, "layer %d exists" % i)
		if layer == null:
			continue
		assert_eq(layer.key, EXPECTED_KEYS[i], "layer %d uses its bespoke key" % i)
		assert_eq(layer.placeholder, EXPECTED_PLACEHOLDERS[i],
			"layer %d keeps its generated placeholder" % i)
		assert_false(layer.front, "layer %d stays behind the ships" % i)


func test_level3_layer_keys_resolve_to_textures() -> void:
	var level := _load_level()
	if level == null:
		return
	var art := level.art
	assert_not_null(art, "level_3 has an art set")
	if art == null:
		return
	assert_eq(art.root_dir, ART_ROOT, "art set is rooted at assets/level3")
	for i in mini(level.backgrounds.size(), EXPECTED_STEMS.size()):
		var layer := level.backgrounds[i]
		if layer == null:
			continue
		var entry := art.lookup(layer.key)
		assert_false(entry.is_empty(), "%s resolves to a texture" % layer.key)
		if entry.is_empty():
			continue
		assert_eq(int(entry.get("frames", 0)), 1, "%s is a static backdrop" % layer.key)
		assert_eq(entry.get("frame_size"), TEXTURE_SIZE,
			"%s is a 1920x1080 texture" % layer.key)
		assert_string_contains(String(entry.get("path", "")),
			"assets/level3/%s/bg_l3a_%s.png" % [BG_SUBDIR, EXPECTED_STEMS[i]],
			"%s resolves to its own Crimson Vein PNG" % layer.key)


func test_level3_layer_speeds_increase_front_to_back() -> void:
	var level := _load_level()
	if level == null:
		return
	var previous := -1.0
	for i in level.backgrounds.size():
		var layer := level.backgrounds[i]
		if layer == null:
			continue
		assert_gt(layer.speed, previous,
			"layer %d scrolls faster than the layer behind it" % i)
		previous = layer.speed
	for i in mini(level.backgrounds.size(), EXPECTED_SPEEDS.size()):
		var layer := level.backgrounds[i]
		if layer == null:
			continue
		assert_almost_eq(layer.speed, EXPECTED_SPEEDS[i], 0.001,
			"layer %d keeps its wired speed" % i)


func test_level3_boss_backgrounds_unchanged() -> void:
	var level := _load_level()
	if level == null:
		return
	assert_eq(level.boss_backgrounds.size(), EXPECTED_BOSS_KEYS.size(),
		"level_3 keeps its three boss layers")
	for i in mini(level.boss_backgrounds.size(), EXPECTED_BOSS_KEYS.size()):
		var layer := level.boss_backgrounds[i]
		assert_not_null(layer, "boss layer %d exists" % i)
		if layer == null:
			continue
		assert_eq(layer.key, EXPECTED_BOSS_KEYS[i],
			"boss layer %d keeps its key" % i)
