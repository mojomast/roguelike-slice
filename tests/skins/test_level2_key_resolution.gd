extends GutTest
## FIX-L2KEYS: the level 2 art set (hardsurface_pixel) falls back to the neon
## set for keys its own folders and audition key map cannot answer, and the
## audition key map now aliases the level 2 boss-approach layers to the
## assets/level2/boss_bg PNGs. Keys that resolved before must keep resolving
## to the same file.

const SKIN_PATH := "res://data/art/hardsurface_pixel.tres"
const BOSS_BG_DIR := "res://assets/level2/boss_bg/"

## Keys level 2 previously failed to resolve (generated placeholders in game).
const PLACEHOLDER_KEYS: Array[String] = [
	"boss_gatekeeper_core",
	"boss_dreadnought_core",
	"hit_flash",
	"capsule",
	"bullet_enemy_needle",
]

const BOSS_BACKDROP_KEYS := {
	"bg_l2b_far": "far.png",
	"bg_l2b_mid": "mid.png",
	"bg_l2b_near": "near.png",
}

## Resolution snapshot taken from main before the fallback and aliases were
## added: enemy/boss sprite keys used by stage_2 plus the three parallax layers.
const EXISTING_PATHS := {
	"bg_layer_0": "res://assets/auditions/hardsurface_pixel/bg_layer_far.png",
	"bg_layer_1": "res://assets/auditions/hardsurface_pixel/bg_layer_mid.png",
	"bg_layer_2": "res://assets/auditions/hardsurface_pixel/bg_layer_near.png",
	"boss_dreadnought": "res://assets/level2/boss_dreadnought.png",
	"boss_gatekeeper": "res://assets/level2/boss_gatekeeper.png",
	"enemy_bomber": "res://assets/level2/enemy_bomber.png",
	"enemy_carrier": "res://assets/level2/enemy_carrier.png",
	"enemy_dart": "res://assets/auditions/hardsurface_pixel/enemy_drone.png",
	"enemy_hornet": "res://assets/level2/enemy_hornet.png",
	"enemy_lancer": "res://assets/level2/enemy_lancer.png",
	"enemy_mine": "res://assets/level2/enemy_mine.png",
	"enemy_orbiter": "res://assets/level2/enemy_orbiter.png",
	"enemy_pulsar": "res://assets/level2/enemy_pulsar.png",
	"enemy_sentinel": "res://assets/level2/enemy_sentinel.png",
	"enemy_shieldbearer": "res://assets/level2/enemy_shieldbearer.png",
	"enemy_sniper": "res://assets/level2/enemy_sniper.png",
	"enemy_spinner": "res://assets/auditions/hardsurface_pixel/enemy_drone.png",
	"enemy_splitter": "res://assets/level2/enemy_splitter.png",
	"enemy_stalker": "res://assets/level2/enemy_stalker.png",
	"enemy_swarmling": "res://assets/level2/enemy_swarmling.png",
	"enemy_turret": "res://assets/auditions/hardsurface_pixel/enemy_gunship.png",
	"enemy_weaver": "res://assets/auditions/hardsurface_pixel/enemy_gunship.png",
}


func _skin() -> SkinDef:
	var skin: SkinDef = load(SKIN_PATH) as SkinDef
	assert_not_null(skin, "hardsurface_pixel skin loads")
	if skin != null:
		skin.clear_cache()
	return skin


func test_level2_placeholder_keys_now_resolve() -> void:
	var skin := _skin()
	if skin == null:
		return
	for key: String in PLACEHOLDER_KEYS:
		var entry: Dictionary = skin.lookup(key)
		assert_false(entry.is_empty(), "%s resolves through the level 2 art set" % key)
		if entry.is_empty():
			continue
		var path := String(entry.get("path", ""))
		assert_ne(path, "", "%s reports a res:// path" % key)
		var texture: Texture2D = entry.get("texture") as Texture2D
		assert_not_null(texture, "%s loads a real texture" % key)
		assert_not_null(SkinDef.load_png(path), "%s PNG exists on disk" % key)


func test_level2_boss_backdrop_keys_resolve_to_level2_boss_bg() -> void:
	var skin := _skin()
	if skin == null:
		return
	for key: String in BOSS_BACKDROP_KEYS:
		var expected_file := String(BOSS_BACKDROP_KEYS[key])
		var entry: Dictionary = skin.lookup(key)
		assert_false(entry.is_empty(), "%s resolves through the level 2 art set" % key)
		if entry.is_empty():
			continue
		var path := String(entry.get("path", ""))
		assert_string_starts_with(path, BOSS_BG_DIR, "%s lives under the level 2 boss_bg folder" % key)
		assert_string_ends_with(path, expected_file, "%s resolves to its own boss backdrop PNG" % key)


func test_level2_existing_keys_unchanged() -> void:
	var skin := _skin()
	if skin == null:
		return
	assert_lte(EXISTING_PATHS.size(), 40, "the snapshot stays small")
	for key: String in EXISTING_PATHS:
		var expected := String(EXISTING_PATHS[key])
		var entry: Dictionary = skin.lookup(key)
		assert_false(entry.is_empty(), "%s still resolves" % key)
		if entry.is_empty():
			continue
		assert_eq(String(entry.get("path", "")), expected, "%s keeps its main resolution" % key)
