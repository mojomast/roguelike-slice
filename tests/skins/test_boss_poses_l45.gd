extends GutTest
## ART-POSE45: Level 4 and 5 boss strips resolve with one frame per phase
## through their level skins (toon_cel / biomech) and loop_frames == 1.

const CASES := [
	{
		"skin": "res://data/art/toon_cel.tres",
		"boss": "res://data/bosses/windup_giant.tres",
		"key": "boss_windup_giant",
		"frame_size": Vector2(280, 250),
	},
	{
		"skin": "res://data/art/toon_cel.tres",
		"boss": "res://data/bosses/ink_tyrant.tres",
		"key": "boss_ink_tyrant",
		"frame_size": Vector2(360, 320),
	},
	{
		"skin": "res://data/art/biomech.tres",
		"boss": "res://data/bosses/hive_guardian.tres",
		"key": "boss_hive_guardian",
		"frame_size": Vector2(280, 250),
	},
	{
		"skin": "res://data/art/biomech.tres",
		"boss": "res://data/bosses/forge_core.tres",
		"key": "boss_forge_core",
		"frame_size": Vector2(360, 320),
	},
]


func test_level45_boss_strips_resolve_with_one_frame_per_phase() -> void:
	for c in CASES:
		var skin: SkinDef = load(String(c["skin"]))
		var boss: BossDef = load(String(c["boss"]))
		var key: String = String(c["key"])
		assert_not_null(skin, "skin loaded for %s" % key)
		assert_not_null(boss, "boss def loaded for %s" % key)
		assert_eq(boss.sprite_key, key, "boss sprite_key matches %s" % key)
		skin.clear_cache()
		var entry: Dictionary = skin.lookup(key)
		assert_false(entry.is_empty(), "%s resolves in %s" % [key, skin.id])
		assert_eq(
			int(entry.get("frames", 0)),
			boss.phases.size(),
			"%s frame count matches phase count" % key
		)
		assert_eq(int(entry.get("loop", 0)), 1, "%s holds 1 loop frame per pose" % key)
		assert_eq(entry.get("frame_size", Vector2.ZERO), c["frame_size"], "%s single-pose frame size" % key)
		for phase_idx in range(boss.phases.size()):
			assert_eq(
				SkinnedSprite.frame_at(entry, 0.0, phase_idx, false),
				phase_idx,
				"%s pose %d selects frame %d" % [key, phase_idx, phase_idx]
			)
