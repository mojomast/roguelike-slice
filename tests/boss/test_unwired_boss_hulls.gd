extends GutTest
## WIRE-14: the blood mid-bosses whose own hull art already shipped on main
## must draw it instead of borrowing another boss's hull.

const BOSS_SPECS: Array[Dictionary] = [
	{"id": "plaque_titan", "key": "boss_plaque_titan", "path": "res://data/bosses/plaque_titan.tres", "frame_size": Vector2(300, 240)},
	{"id": "aneurysm", "key": "boss_aneurysm", "path": "res://data/bosses/aneurysm.tres", "frame_size": Vector2(280, 250)},
	{"id": "leech_queen", "key": "boss_leech_queen", "path": "res://data/bosses/leech_queen.tres", "frame_size": Vector2(288, 224)},
]
const SKIN_PATHS: Array[String] = [
	"res://data/art/blood_flesh.tres",
	"res://data/art/neon_synthwave.tres",
]


func test_plaque_titan_aneurysm_leech_queen_use_their_own_keys() -> void:
	for spec: Dictionary in BOSS_SPECS:
		var key: String = String(spec["key"])
		var boss_def: BossDef = load(String(spec["path"]))
		assert_not_null(boss_def, "boss resource loads: %s" % spec["path"])
		assert_eq(String(boss_def.id), String(spec["id"]), "%s id" % key)
		assert_eq(boss_def.sprite_key, key, "%s uses its own hull key" % key)


func test_those_keys_resolve_with_their_declared_pose_count() -> void:
	var skins: Array[SkinDef] = []
	for path: String in SKIN_PATHS:
		var skin: SkinDef = load(path)
		assert_not_null(skin, "art set loads: %s" % path)
		if skin == null:
			continue
		skin.clear_cache()
		skins.append(skin)

	for spec: Dictionary in BOSS_SPECS:
		var key: String = String(spec["key"])
		var boss_def: BossDef = load(String(spec["path"]))
		assert_not_null(boss_def, "boss resource loads: %s" % spec["path"])
		if boss_def == null:
			continue
		var poses: int = boss_def.phases.size()
		var expected_size: Vector2 = spec["frame_size"] as Vector2
		for skin: SkinDef in skins:
			var entry: Dictionary = skin.lookup(key)
			assert_false(entry.is_empty(), "%s resolves %s" % [skin.id, key])
			assert_eq(int(entry.get("frames", 0)), poses,
					"%s:%s has one frame per phase" % [skin.id, key])
			assert_eq(int(entry.get("loop", 0)), 1,
					"%s:%s holds one frame per pose" % [skin.id, key])
			assert_eq(entry.get("frame_size", Vector2.ZERO) as Vector2, expected_size,
					"%s:%s frame size" % [skin.id, key])
			for pose_idx: int in range(poses):
				assert_eq(
					SkinnedSprite.frame_at(entry, 0.0, pose_idx, false),
					pose_idx,
					"%s:%s pose %d selects frame %d" % [skin.id, key, pose_idx, pose_idx],
				)
