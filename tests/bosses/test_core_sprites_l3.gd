extends GutTest
## WIRE-15B: the level 3 bosses use their own six-frame core strips instead of
## the shared `boss_core_warden_core` stand-in. Each core resolves through the
## blood_flesh art set (falling back to neon_synthwave) to a 318x53 strip of six
## 53x53 frames in assets/level1/extras.

const HEART: BossDef = preload("res://data/bosses/heart_of_the_vein.tres")
const CLOT: BossDef = preload("res://data/bosses/clot_colossus.tres")
const PLAQUE: BossDef = preload("res://data/bosses/plaque_titan.tres")
const ANEURYSM: BossDef = preload("res://data/bosses/aneurysm.tres")
const LEECH: BossDef = preload("res://data/bosses/leech_queen.tres")
const BLOOD_FLESH_PATH := "res://data/art/blood_flesh.tres"
const EXPECTED_FRAMES := 6
const FRAME_SIZE := Vector2(53, 53)


func _art(path: String) -> SkinDef:
	var skin: SkinDef = load(path)
	assert_not_null(skin, "%s loads" % path)
	return skin


func _assert_core(skin: SkinDef, key: String) -> void:
	assert_not_null(skin, "the art set for %s loads" % key)
	if skin == null:
		return
	var entry := skin.lookup(key)
	assert_false(entry.is_empty(), "%s resolves through %s" % [key, skin.id])
	if entry.is_empty():
		return
	assert_eq(int(entry["frames"]), EXPECTED_FRAMES, "%s is a six-frame strip" % key)
	assert_eq(entry["frame_size"], FRAME_SIZE, "%s frames are 53x53" % key)
	var texture: Texture2D = entry["texture"] as Texture2D
	assert_not_null(texture, "%s has a texture" % key)
	if texture != null:
		assert_eq(texture.get_width(), int(FRAME_SIZE.x) * EXPECTED_FRAMES,
			"%s strip is 318 px wide" % key)
		assert_eq(texture.get_height(), int(FRAME_SIZE.y), "%s strip is 53 px tall" % key)
	var path := String(entry["path"])
	assert_string_contains(path, "%s.png" % key, "%s resolves to its own PNG" % key)
	var stand_in := skin.lookup("boss_core_warden_core")
	assert_false(stand_in.is_empty(), "%s still resolves the shared stand-in" % skin.id)
	if not stand_in.is_empty():
		assert_ne(path, String(stand_in["path"]), "%s is not the shared stand-in" % key)


func test_level3_bosses_use_their_own_core_keys() -> void:
	assert_eq(HEART.core_sprite_key, "boss_heart_of_the_vein_core",
		"the Heart of the Vein names its own core")
	assert_eq(CLOT.core_sprite_key, "boss_clot_colossus_core",
		"the Clot Colossus names its own core")
	assert_eq(PLAQUE.core_sprite_key, "boss_plaque_titan_core",
		"the Plaque Titan names its own core")
	assert_eq(ANEURYSM.core_sprite_key, "boss_aneurysm_core",
		"the Aneurysm names its own core")
	assert_eq(LEECH.core_sprite_key, "boss_leech_queen_core",
		"the Leech Queen names its own core")


func test_level3_core_keys_resolve_with_six_frames() -> void:
	var blood_flesh := _art(BLOOD_FLESH_PATH)
	_assert_core(blood_flesh, HEART.core_sprite_key)
	_assert_core(blood_flesh, CLOT.core_sprite_key)
	_assert_core(blood_flesh, PLAQUE.core_sprite_key)
	_assert_core(blood_flesh, ANEURYSM.core_sprite_key)
	_assert_core(blood_flesh, LEECH.core_sprite_key)
