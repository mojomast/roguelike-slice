extends GutTest
## WIRE-L2BG contract tests: level 2 'Iron Lattice' draws its normal (non-boss)
## parallax from the four bespoke assets/level2/backgrounds layers instead of
## the generic bg_layer_0/1/2 placeholders. The boss backdrop is untouched.

const LEVEL_ID := &"level_2"
const EXPECTED_KEYS: Array[String] = [
	"bg_l2a_sky", "bg_l2a_far", "bg_l2a_mid", "bg_l2a_near",
]
const EXPECTED_STEMS: Array[String] = ["sky", "far", "mid", "near"]
const EXPECTED_BOSS_KEYS: Array[String] = ["bg_l2b_far", "bg_l2b_mid", "bg_l2b_near"]
const LAYER_SIZE := Vector2(1920, 1080)


func after_each() -> void:
	SkinLibrary.select(SkinLibrary.LEVEL_STYLE)
	LevelLibrary.reset()


func _level() -> LevelDef:
	return LevelLibrary.by_id(LEVEL_ID)


func test_level2_uses_four_bespoke_layers() -> void:
	var level := _level()
	assert_not_null(level, "level_2 is loaded by LevelLibrary")
	if level == null:
		return
	assert_eq(level.backgrounds.size(), EXPECTED_KEYS.size(),
		"level_2 declares four normal parallax layers")
	for i in mini(level.backgrounds.size(), EXPECTED_KEYS.size()):
		var layer := level.backgrounds[i]
		assert_not_null(layer, "normal layer %d exists" % i)
		if layer == null:
			continue
		assert_eq(layer.key, EXPECTED_KEYS[i],
			"normal layer %d uses its bespoke Iron Lattice key" % i)
		assert_false(layer.front, "normal layer %d stays behind the ships" % i)


func test_level2_layer_keys_resolve_to_textures() -> void:
	var level := _level()
	assert_not_null(level, "level_2 is loaded by LevelLibrary")
	if level == null:
		return
	var art := level.art
	assert_not_null(art, "level_2 has an art set")
	if art == null:
		return
	for i in EXPECTED_KEYS.size():
		var key := EXPECTED_KEYS[i]
		var entry := art.lookup(key)
		assert_false(entry.is_empty(), "%s resolves through the level art set" % key)
		if entry.is_empty():
			continue
		var texture: Texture2D = entry.get("texture") as Texture2D
		assert_not_null(texture, "%s resolves to a real texture" % key)
		if texture == null:
			continue
		assert_eq(texture.get_size(), LAYER_SIZE,
			"%s is a full 1920x1080 backdrop" % key)
		assert_string_contains(String(entry.get("path", "")),
			"assets/level2/backgrounds/bg_l2a_%s.png" % EXPECTED_STEMS[i],
			"%s resolves to its own Iron Lattice PNG" % key)


func test_level2_layer_speeds_increase_front_to_back() -> void:
	var level := _level()
	assert_not_null(level, "level_2 is loaded by LevelLibrary")
	if level == null:
		return
	var previous_speed := 0.0
	for i in level.backgrounds.size():
		var layer := level.backgrounds[i]
		assert_not_null(layer, "normal layer %d exists" % i)
		if layer == null:
			continue
		assert_gt(layer.speed, previous_speed,
			"normal layer %d scrolls faster than the layer behind it" % i)
		previous_speed = layer.speed


func test_level2_boss_backgrounds_unchanged() -> void:
	var level := _level()
	assert_not_null(level, "level_2 is loaded by LevelLibrary")
	if level == null:
		return
	assert_eq(level.boss_backgrounds.size(), EXPECTED_BOSS_KEYS.size(),
		"level_2 still declares three boss layers")
	for i in mini(level.boss_backgrounds.size(), EXPECTED_BOSS_KEYS.size()):
		var layer := level.boss_backgrounds[i]
		assert_not_null(layer, "boss layer %d exists" % i)
		if layer == null:
			continue
		assert_eq(layer.key, EXPECTED_BOSS_KEYS[i],
			"boss layer %d keeps its key" % i)
