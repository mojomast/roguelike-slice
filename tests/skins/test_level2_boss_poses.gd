extends GutTest
## ART-POSE2: Level 2 bosses resolve as multi-pose strips with one frame per phase.

const SKIN_PATH := "res://data/art/neon_synthwave.tres"
const EXPECTED_BOSSES := [
	{"boss": "res://data/bosses/gatekeeper.tres", "key": "boss_gatekeeper", "frame_size": Vector2(384, 256)},
	{"boss": "res://data/bosses/dreadnought.tres", "key": "boss_dreadnought", "frame_size": Vector2(512, 256)},
	{"boss": "res://data/bosses/overseer.tres", "key": "boss_overseer", "frame_size": Vector2(320, 320)},
	{"boss": "res://data/bosses/seraph_engine.tres", "key": "boss_seraph_engine", "frame_size": Vector2(384, 288)},
	{"boss": "res://data/bosses/hive_mother.tres", "key": "boss_hive_mother", "frame_size": Vector2(288, 224)},
]


func test_level2_boss_strips_resolve_with_one_frame_per_phase() -> void:
	var skin: SkinDef = load(SKIN_PATH) as SkinDef
	assert_not_null(skin, "neon_synthwave skin loads")
	skin.clear_cache()

	for spec: Dictionary in EXPECTED_BOSSES:
		var boss_path: String = String(spec["boss"])
		var key: String = String(spec["key"])
		var expected_size: Vector2 = spec["frame_size"] as Vector2
		var boss: BossDef = load(boss_path) as BossDef
		assert_not_null(boss, "BossDef loads: %s" % boss_path)
		assert_eq(boss.sprite_key, key, "BossDef sprite_key matches %s" % key)

		var entry: Dictionary = skin.lookup(key)
		assert_false(entry.is_empty(), "%s resolves in neon_synthwave skin" % key)
		var phases: int = boss.phases.size()
		assert_eq(int(entry["frames"]), phases, "%s frame count matches phase count" % key)
		assert_eq(int(entry["loop"]), 1, "%s loop_frames is 1 (one static pose per phase)" % key)
		assert_eq(entry["frame_size"] as Vector2, expected_size, "%s frame_size matches single pose" % key)

		for phase_idx: int in range(phases):
			assert_eq(
				SkinnedSprite.frame_at(entry, 0.0, phase_idx, false),
				phase_idx,
				"%s pose %d selects frame %d at t=0" % [key, phase_idx, phase_idx]
			)
			assert_eq(
				SkinnedSprite.frame_at(entry, 1.5, phase_idx, false),
				phase_idx,
				"%s pose %d holds frame %d over time" % [key, phase_idx, phase_idx]
			)


# FIX-L2POSE: the hardsurface_pixel art set (level 2) must resolve both boss
# hulls as three-pose strips with one frame per phase.
const L2_SKIN_PATH := "res://data/art/hardsurface_pixel.tres"
const L2_KEY_MAP_PATH := "res://data/art/audition_keys.tres"
const L1_KEY_MAP_PATH := "res://data/art/level1_keys.tres"
const L2_BOSS_KEYS: Array[String] = ["boss_gatekeeper", "boss_dreadnought"]
const L2_POSES := 3


func _l2_skin() -> SkinDef:
	var skin: SkinDef = load(L2_SKIN_PATH) as SkinDef
	assert_not_null(skin, "hardsurface_pixel skin loads")
	if skin != null:
		skin.clear_cache()
	return skin


func _assert_three_pose_strip(key: String, expected_frame_width: int) -> void:
	var skin: SkinDef = _l2_skin()
	if skin == null:
		return
	var entry: Dictionary = skin.lookup(key)
	assert_false(entry.is_empty(), "%s resolves in hardsurface_pixel" % key)
	if entry.is_empty():
		return
	assert_eq(int(entry.get("frames", 0)), L2_POSES, "%s resolves three pose frames" % key)
	assert_eq(int(entry.get("loop", 0)), 1, "%s holds one frame per pose" % key)
	var texture: Texture2D = SkinDef.load_png(String(entry.get("path", "")))
	assert_not_null(texture, "%s PNG loads" % key)
	if texture == null:
		return
	assert_eq(texture.get_width(), expected_frame_width * L2_POSES, "%s strip is three frames wide" % key)
	var expected_width: int = int(texture.get_width() / float(L2_POSES))
	var frame_size: Vector2 = entry.get("frame_size", Vector2.ZERO) as Vector2
	assert_eq(int(frame_size.x), expected_width, "%s frame width is image width / 3" % key)
	assert_eq(int(frame_size.y), texture.get_height(), "%s frame height is image height" % key)


func test_gatekeeper_resolves_three_pose_frames() -> void:
	_assert_three_pose_strip("boss_gatekeeper", 384)


func test_dreadnought_resolves_three_pose_frames() -> void:
	_assert_three_pose_strip("boss_dreadnought", 512)


func test_level2_keys_match_level1_keys_for_l2_bosses() -> void:
	var l2_keys: ArtKeyMap = load(L2_KEY_MAP_PATH) as ArtKeyMap
	var l1_keys: ArtKeyMap = load(L1_KEY_MAP_PATH) as ArtKeyMap
	assert_not_null(l2_keys, "audition key map loads")
	assert_not_null(l1_keys, "level1 key map loads")
	if l2_keys == null or l1_keys == null:
		return
	for key: String in L2_BOSS_KEYS:
		assert_eq(
			int(l2_keys.frame_counts.get(key, -1)),
			int(l1_keys.frame_counts.get(key, -1)),
			"%s frame count matches level1_keys" % key
		)
		assert_eq(
			int(l2_keys.loop_frames.get(key, -1)),
			int(l1_keys.loop_frames.get(key, -1)),
			"%s loop frames match level1_keys" % key
		)
