extends GutTest
## WIRE-11: the level 4/5 bosses use their own six-frame core strips instead
## of the shared `boss_core_warden_core` stand-in. Each core resolves through
## the matching art set (toon_cel for level 4, biomech for level 5) to a
## 318x53 strip of six 53x53 frames.

const WINDUP: BossDef = preload("res://data/bosses/windup_giant.tres")
const INK: BossDef = preload("res://data/bosses/ink_tyrant.tres")
const HIVE: BossDef = preload("res://data/bosses/hive_guardian.tres")
const FORGE: BossDef = preload("res://data/bosses/forge_core.tres")
const TOON_CEL_PATH := "res://data/art/toon_cel.tres"
const BIOMECH_PATH := "res://data/art/biomech.tres"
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


func test_level45_bosses_use_their_own_core_keys() -> void:
	assert_eq(WINDUP.core_sprite_key, "boss_windup_giant_core",
		"the Windup Giant names its own core")
	assert_eq(INK.core_sprite_key, "boss_ink_tyrant_core",
		"the Ink Tyrant names its own core")
	assert_eq(HIVE.core_sprite_key, "boss_hive_guardian_core",
		"the Hive Guardian names its own core")
	assert_eq(FORGE.core_sprite_key, "boss_forge_core_core",
		"the Forge Core names its own core")


func test_level45_core_keys_resolve_with_six_frames() -> void:
	var toon_cel := _art(TOON_CEL_PATH)
	_assert_core(toon_cel, WINDUP.core_sprite_key)
	_assert_core(toon_cel, INK.core_sprite_key)
	var biomech := _art(BIOMECH_PATH)
	_assert_core(biomech, HIVE.core_sprite_key)
	_assert_core(biomech, FORGE.core_sprite_key)
