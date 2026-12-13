extends GutTest
## WIRE-15A: the level 1/2 bosses use their own six-frame core strips instead
## of the shared `boss_core_warden_core` stand-in. Each core resolves through
## the level 1 neon art set to a 318x53 strip of six 53x53 frames.

const GATEKEEPER: BossDef = preload("res://data/bosses/gatekeeper.tres")
const DREADNOUGHT: BossDef = preload("res://data/bosses/dreadnought.tres")
const SERAPH: BossDef = preload("res://data/bosses/seraph_engine.tres")
const HIVE_MOTHER: BossDef = preload("res://data/bosses/hive_mother.tres")
const NEON_PATH := "res://data/art/neon_synthwave.tres"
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


func test_level12_bosses_use_their_own_core_keys() -> void:
	assert_eq(GATEKEEPER.core_sprite_key, "boss_gatekeeper_core",
		"the Gatekeeper names its own core")
	assert_eq(DREADNOUGHT.core_sprite_key, "boss_dreadnought_core",
		"the Dreadnought names its own core")
	assert_eq(SERAPH.core_sprite_key, "boss_seraph_engine_core",
		"the Seraph Engine names its own core")
	assert_eq(HIVE_MOTHER.core_sprite_key, "boss_hive_mother_core",
		"the Hive Mother names its own core")


func test_level12_core_keys_resolve_with_six_frames() -> void:
	var neon := _art(NEON_PATH)
	_assert_core(neon, GATEKEEPER.core_sprite_key)
	_assert_core(neon, DREADNOUGHT.core_sprite_key)
	_assert_core(neon, SERAPH.core_sprite_key)
	_assert_core(neon, HIVE_MOTHER.core_sprite_key)
