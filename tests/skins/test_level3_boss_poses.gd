extends GutTest
## Level 3 boss strips resolve with one frame per boss phase (ART-POSE3).

const BLOOD_SKIN_PATH := "res://data/art/blood_flesh.tres"
const NEON_SKIN_PATH := "res://data/art/neon_synthwave.tres"

const BOSS_SPECS: Array[Dictionary] = [
	{"key": "boss_clot_colossus", "boss_tres": "res://data/bosses/clot_colossus.tres", "frame_size": Vector2(256, 224), "poses": 2},
	{"key": "boss_leech_queen", "boss_tres": "res://data/bosses/leech_queen.tres", "frame_size": Vector2(288, 224), "poses": 2},
	{"key": "boss_plaque_titan", "boss_tres": "res://data/bosses/plaque_titan.tres", "frame_size": Vector2(300, 240), "poses": 2},
	{"key": "boss_aneurysm", "boss_tres": "res://data/bosses/aneurysm.tres", "frame_size": Vector2(280, 250), "poses": 2},
	{"key": "boss_heart_of_the_vein", "boss_tres": "res://data/bosses/heart_of_the_vein.tres", "frame_size": Vector2(352, 320), "poses": 3},
]


func test_level3_boss_strips_resolve_with_one_frame_per_phase() -> void:
	var blood_skin: SkinDef = load(BLOOD_SKIN_PATH)
	var neon_skin: SkinDef = load(NEON_SKIN_PATH)
	assert_not_null(blood_skin, "blood_flesh skin loads")
	assert_not_null(neon_skin, "neon_synthwave skin loads")
	blood_skin.clear_cache()
	neon_skin.clear_cache()

	var skins: Array[SkinDef] = [blood_skin, neon_skin]
	for spec: Dictionary in BOSS_SPECS:
		var key: String = String(spec["key"])
		var boss_path: String = String(spec["boss_tres"])
		var expected_size: Vector2 = spec["frame_size"] as Vector2
		var expected_poses: int = int(spec["poses"])

		var boss_def: BossDef = load(boss_path)
		assert_not_null(boss_def, "boss resource loads: %s" % boss_path)
		assert_eq(boss_def.phases.size(), expected_poses, "%s phase count matches pose count" % key)

		for skin: SkinDef in skins:
			var entry: Dictionary = skin.lookup(key)
			assert_false(entry.is_empty(), "%s resolves %s" % [skin.id, key])
			assert_eq(int(entry.get("frames", 0)), expected_poses, "%s:%s frame count" % [skin.id, key])
			assert_eq(int(entry.get("loop", 0)), 1, "%s:%s loop_frames is 1" % [skin.id, key])
			assert_eq(entry.get("frame_size", Vector2.ZERO) as Vector2, expected_size, "%s:%s frame size" % [skin.id, key])
			for pose_idx: int in range(expected_poses):
				assert_eq(
					SkinnedSprite.frame_at(entry, 0.0, pose_idx, false),
					pose_idx,
					"%s:%s pose %d selects frame %d" % [skin.id, key, pose_idx, pose_idx],
				)
				assert_eq(
					SkinnedSprite.frame_at(entry, 10.0, pose_idx, false),
					pose_idx,
					"%s:%s pose %d holds steady over time" % [skin.id, key, pose_idx],
				)
