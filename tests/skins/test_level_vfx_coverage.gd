extends GutTest
## TST-5: the six combat VFX keys every level relies on must resolve from
## that level's own art folder, not from a search dir or the shared neon
## fallback, and their strips must carry the frame count the animation
## expects. Level 2 is authored flat in assets/level2 (its skin has no
## root_dir), levels 3-5 are rooted in their own assets/level<N>.
##
## The expected frame counts come from data/art/level1_keys.tres at runtime,
## never a hand-written table, so an art-table change drives the guard.

const LEVEL_2_PATH := "res://data/levels/level_2.tres"
const LEVEL_3_PATH := "res://data/levels/level_3.tres"
const LEVEL_4_PATH := "res://data/levels/level_4.tres"
const LEVEL_5_PATH := "res://data/levels/level_5.tres"
const LEVEL_2_ROOT := "res://assets/level2"
const LEVEL_3_ROOT := "res://assets/level3"
const LEVEL_4_ROOT := "res://assets/level4"
const LEVEL_5_ROOT := "res://assets/level5"
const KEY_MAP_PATH := "res://data/art/level1_keys.tres"

const VFX_KEYS: Array[String] = [
	"explosion_small", "explosion_large", "impact_spark",
	"smoke_puff", "shockwave_ring", "muzzle_flash",
]


func test_level2_vfx_keys_resolve_in_level_dir() -> void:
	_assert_level_vfx_resolve_in_root(LEVEL_2_PATH, LEVEL_2_ROOT)


func test_level3_vfx_keys_resolve_in_level_dir() -> void:
	_assert_level_vfx_resolve_in_root(LEVEL_3_PATH, LEVEL_3_ROOT)


func test_level4_vfx_keys_resolve_in_level_dir() -> void:
	_assert_level_vfx_resolve_in_root(LEVEL_4_PATH, LEVEL_4_ROOT)


func test_level5_vfx_keys_resolve_in_level_dir() -> void:
	_assert_level_vfx_resolve_in_root(LEVEL_5_PATH, LEVEL_5_ROOT)


func _assert_level_vfx_resolve_in_root(level_path: String, root_dir: String) -> void:
	var level := load(level_path) as LevelDef
	assert_not_null(level, "%s loads" % level_path)
	if level == null:
		return
	var skin := level.art
	assert_not_null(skin, "%s has an art set" % level_path)
	if skin == null:
		return
	var key_map := load(KEY_MAP_PATH) as ArtKeyMap
	assert_not_null(key_map, "%s loads" % KEY_MAP_PATH)
	if key_map == null:
		return

	skin.clear_cache()
	var prefix := root_dir + "/"
	for key: String in VFX_KEYS:
		var entry: Dictionary = skin.lookup(key)
		assert_false(entry.is_empty(), "%s resolves %s" % [level_path, key])
		if entry.is_empty():
			continue
		var resolved := String(entry.get("path", ""))
		assert_true(resolved.begins_with(prefix),
			"%s resolves %s inside %s (got %s)" % [level_path, key, root_dir, resolved])
		var expected := int(key_map.frame_counts.get(key, -1))
		assert_gt(expected, 0, "%s declares a frame count for %s" % [KEY_MAP_PATH, key])
		assert_eq(int(entry.get("frames", 0)), expected,
			"%s plays %s at %d frames (got %d)" % [level_path, key, expected, int(entry.get("frames", 0))])
