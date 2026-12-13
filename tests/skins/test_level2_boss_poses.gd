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
