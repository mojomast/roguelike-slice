extends GutTest
## TST-COVER-C: placeholder art and backdrops always produce a usable texture,
## including for keys the real art sets have not shipped yet.

## Keys PlaceholderArt draws itself (see src/skins/placeholder_art.gd).
const PLACEHOLDER_ART_KEYS: Array[String] = [
	"player_ship", "option", "enemy_dart", "enemy_weaver", "enemy_turret",
	"enemy_spinner", "boss_core_warden", "boss_core_warden_core", "capsule",
	"bullet_missile",
]
const BACKDROP_KEYS: Array[String] = ["bg_layer_0", "bg_layer_1", "bg_layer_2", "bg_layer_3"]
const SEED := 3


func _known_keys() -> Array[String]:
	var keys: Array[String] = []
	for key in SkinLibrary.CORE_KEYS:
		_add_once(keys, key)
	for key in PLACEHOLDER_ART_KEYS:
		_add_once(keys, key)
	for key in SkinLibrary.STYLE_BG_KEYS:
		_add_once(keys, key)
	return keys


func _add_once(keys: Array[String], key: String) -> void:
	if key != "" and not keys.has(key):
		keys.append(key)


func test_every_known_art_key_makes_a_texture() -> void:
	var keys := _known_keys()
	assert_gt(keys.size(), 0, "there are known art keys to cover")
	for key in keys:
		var tex := PlaceholderBackdrops.texture(key, SEED)
		assert_not_null(tex, "%s has a placeholder texture" % key)
		assert_gt(tex.get_width(), 0, "%s texture has a width" % key)
		assert_gt(tex.get_height(), 0, "%s texture has a height" % key)


func test_backdrop_layers_cover_bg_layer_0_to_3() -> void:
	var want := Vector2(PlaceholderBackdrops.W, PlaceholderBackdrops.H)
	for key in BACKDROP_KEYS:
		var tex := PlaceholderBackdrops.texture(key, SEED)
		assert_not_null(tex, "%s placeholder exists" % key)
		assert_eq(tex.get_size(), want, "%s fills the half-resolution layer" % key)


func test_unknown_key_returns_a_fallback_not_null() -> void:
	var tex := PlaceholderBackdrops.texture("tst_cover_c_no_such_key", SEED)
	assert_not_null(tex, "an unknown key still gets a texture")
	assert_eq(tex.get_size(), Vector2(PlaceholderBackdrops.W, PlaceholderBackdrops.H),
		"the documented fallback is a blank full-size layer")
	var img := tex.get_image()
	assert_not_null(img, "the fallback wraps a real image")
	assert_false(img.is_empty(), "the fallback image is not empty")
