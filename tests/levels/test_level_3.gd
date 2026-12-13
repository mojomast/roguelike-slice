extends GutTest
## LVL-3 contract tests: Level 3 is the blood level ("Crimson Vein"), follows
## Level 2 in sector order, keeps the neon protagonist, reuses stage 2's waves
## on stage 3, enables the blood VFX role, and ships a six-segment track.

const LEVEL_ID := &"level_3"
const STAGE_ID := &"stage_3"
const ART_ID := "blood_flesh"
const HERO_ID := "protagonist_neon"
const TRACK_PATH := "res://data/levels/tracks/level_3_track.tres"
const ART_ROOT := "res://assets/level3/track"
const STAGE_2 := preload("res://data/stages/stage_2.tres")
const NEON_TINT := preload("res://data/vfx/tints/neon_synthwave.tres")
const ENEMIES_DIR := "res://data/enemies"
const EXPECTED_ORDER := 3
const SEGMENT_IDS: Array[StringName] = [
	&"s01_vein_gate", &"s02_artery_tunnel", &"s03_heart_chamber",
	&"s04_marrow_falls", &"s05_clot_fields", &"s06_womb_arena",
]
const SEGMENT_NAMES: Array[String] = [
	"Vein Gate", "Artery Tunnel", "Heart Chamber",
	"Marrow Falls", "Clot Fields", "Womb Arena",
]
const BLOOD := Color(0.78, 0.03, 0.06, 1)
const BLOOD_DARK := Color(0.32, 0, 0.03, 1)
const BILE := Color(0.9, 0.75, 0.2, 1)


func after_each() -> void:
	SkinLibrary.select(SkinLibrary.LEVEL_STYLE)
	LevelLibrary.reset()


func test_level_3_validates() -> void:
	var level := LevelLibrary.by_id(LEVEL_ID)
	assert_not_null(level, "level_3 is loaded by LevelLibrary")
	assert_eq(level.validate(), PackedStringArray(), "level_3 validates cleanly")
	assert_eq(level.order, EXPECTED_ORDER, "level_3 has order = 3")
	assert_eq(level.display_name, "Crimson Vein", "level_3 is the blood level")
	assert_eq(level.stage.id, STAGE_ID, "level_3 plays stage_3")
	assert_not_null(level.palette, "level_3 has a palette")
	assert_eq(level.palette.id, &"blood_flesh")
	assert_not_null(level.vfx_tint, "level_3 has a VFX tint")
	assert_eq(level.vfx_tint.id, &"blood_flesh")
	assert_not_null(level.music, "level_3 reuses the level 2 music cue")
	assert_eq(level.music.validate(), PackedStringArray(), "level_3 music validates")
	assert_not_null(level.track, "level_3 is a full-length track")
	assert_eq(level.track, load(TRACK_PATH) as LevelTrackDef)
	assert_eq(level.track.validate(), PackedStringArray(), "level_3 track validates")

	var art := level.art
	assert_not_null(art, "level_3 has an art set")
	assert_eq(art.id, ART_ID)
	assert_eq(art.root_dir, "res://assets/level3", "art set is rooted at assets/level3")


func test_level_3_follows_level_2() -> void:
	var levels := LevelLibrary.all()
	assert_gte(levels.size(), 3, "at least three levels exist")
	assert_eq(levels[0].id, &"level_1", "level_1 is first")
	assert_eq(levels[1].id, &"level_2", "level_2 is second")
	assert_eq(levels[2].id, LEVEL_ID, "level_3 is third")
	assert_eq(LevelLibrary.for_sector(0).id, &"level_1", "sector 1 plays level_1")
	assert_eq(LevelLibrary.for_sector(1).id, &"level_2", "sector 2 plays level_2")
	assert_eq(LevelLibrary.for_sector(2).id, LEVEL_ID, "sector 3 plays level_3")


func test_level_3_keeps_neon_protagonist() -> void:
	var level := LevelLibrary.by_id(LEVEL_ID)
	assert_not_null(level)
	assert_not_null(level.protagonist, "level_3 assigns a protagonist art set")
	assert_eq(level.protagonist.id, HERO_ID)
	assert_true(level.protagonist.covers("player_ship"), "protagonist covers hero ship")
	assert_false(level.protagonist.covers("enemy_dart"), "protagonist does not cover enemies")

	SkinLibrary.select(SkinLibrary.LEVEL_STYLE)
	LevelLibrary.activate(level)
	var hero_entry := SkinLibrary.lookup("player_ship")
	assert_false(hero_entry.is_empty(), "player_ship resolves under level_3")
	assert_false(String(hero_entry.get("path", "")).contains("assets/level3"),
		"player_ship stays on the neon protagonist set")
	var enemy_entry := SkinLibrary.lookup("enemy_dart")
	assert_false(enemy_entry.is_empty(), "enemy_dart resolves through the fallback chain")


func test_stage_3_waves_name_known_enemies() -> void:
	var level := LevelLibrary.by_id(LEVEL_ID)
	assert_not_null(level)
	var stage := level.stage
	assert_not_null(stage, "level_3 has a stage")
	assert_eq(stage.id, STAGE_ID)
	assert_gte(stage.waves.size(), STAGE_2.waves.size(), "stage_3 starts with stage_2's waves")
	assert_almost_eq(stage.duration, STAGE_2.duration, 0.001, "stage_3 copies stage_2's duration")
	assert_not_null(stage.boss, "stage_3 ends with a boss")
	assert_eq(stage.boss.id, &"heart_of_the_vein", "stage_3 ends with the blood level boss (HOOK-8)")

	var known_ids := {}
	for res in ResourceDirectory.load_all(ENEMIES_DIR):
		if res is EnemyDef:
			var enemy_def := res as EnemyDef
			known_ids[enemy_def.id] = true
	assert_gt(known_ids.size(), 0, "data/enemies defines known enemies")

	for i in stage.waves.size():
		var wave: WaveDef = stage.waves[i]
		assert_not_null(wave, "wave %d is not null" % i)
		assert_not_null(wave.enemy, "wave %d names an enemy" % i)
		assert_true(known_ids.has(wave.enemy.id),
			"wave %d enemy '%s' exists in %s" % [i, wave.enemy.id, ENEMIES_DIR])
		if i >= STAGE_2.waves.size():
			# HOOK-9: extra blood waves fill the track stretch after stage_2's mirror ends.
			assert_gt(wave.time, STAGE_2.duration, "extra wave %d comes after the mirrored waves" % i)
			continue
		var source: WaveDef = STAGE_2.waves[i]
		assert_almost_eq(wave.time, source.time, 0.001, "wave %d keeps stage_2's time" % i)


func test_stage_3_has_no_stage_2_enemy_at_the_same_time() -> void:
	var level := LevelLibrary.by_id(LEVEL_ID)
	assert_not_null(level)
	var stage := level.stage
	assert_not_null(stage, "level_3 has a stage")
	for wave: WaveDef in stage.waves:
		assert_not_null(wave)
		assert_not_null(wave.enemy)
		for source: WaveDef in STAGE_2.waves:
			if absf(wave.time - source.time) <= 0.001:
				assert_ne(wave.enemy.id, source.enemy.id,
					"%s at %.2fs is themed away from stage_2's %s"
					% [wave.enemy.id, wave.time, source.enemy.id])


func test_stage_3_wave_times_and_counts_match_stage_2_prefix() -> void:
	var level := LevelLibrary.by_id(LEVEL_ID)
	assert_not_null(level)
	var stage := level.stage
	assert_not_null(stage, "level_3 has a stage")
	assert_gte(stage.waves.size(), STAGE_2.waves.size(), "stage_3 keeps stage_2's wave prefix")
	for i in STAGE_2.waves.size():
		var wave: WaveDef = stage.waves[i]
		var source: WaveDef = STAGE_2.waves[i]
		assert_almost_eq(wave.time, source.time, 0.001, "wave %d keeps stage_2's time" % i)
		assert_eq(wave.count, source.count, "wave %d keeps stage_2's count" % i)
		assert_almost_eq(wave.interval, source.interval, 0.001, "wave %d keeps stage_2's interval" % i)
		assert_eq(wave.formation, source.formation, "wave %d keeps stage_2's formation" % i)
		assert_almost_eq(wave.y, source.y, 0.001, "wave %d keeps stage_2's path height" % i)
		assert_almost_eq(wave.spacing, source.spacing, 0.001, "wave %d keeps stage_2's spacing" % i)
		assert_almost_eq(wave.snake_amplitude, source.snake_amplitude, 0.001,
			"wave %d keeps stage_2's snake amplitude" % i)
		assert_almost_eq(wave.snake_period, source.snake_period, 0.001,
			"wave %d keeps stage_2's snake period" % i)
		assert_eq(wave.mirrorable, source.mirrorable, "wave %d keeps stage_2's mirroring" % i)
		assert_eq(wave.formation_drop, source.formation_drop, "wave %d keeps stage_2's drop rule" % i)


func test_level_3_tint_enables_blood_role() -> void:
	var level := LevelLibrary.by_id(LEVEL_ID)
	assert_not_null(level)
	var tint := level.vfx_tint
	assert_not_null(tint)
	assert_eq(tint.resolve_color(&"blood", Color.WHITE), BLOOD, "blood role enables gore colour")
	assert_eq(tint.resolve_color(&"blood_dark", Color.WHITE), BLOOD_DARK, "blood_dark role remaps")
	assert_eq(tint.resolve_color(&"bile", Color.WHITE), BILE, "bile role remaps")
	assert_gt(tint.tint.r, tint.tint.g, "VFX tint warms toward red (R > G)")
	assert_gt(tint.tint.g, tint.tint.b, "VFX tint warms toward red (G > B)")
	assert_lt(tint.glow_intensity_mult, NEON_TINT.glow_intensity_mult,
		"blood glow is slightly lower than neon")


func test_level_3_track_has_six_blood_segments() -> void:
	var track := load(TRACK_PATH) as LevelTrackDef
	assert_not_null(track, "level_3 track loads")
	assert_eq(track.id, &"level_3_track")
	assert_eq(track.art_root, ART_ROOT, "track art lives under assets/level3/track")
	assert_eq(track.segments.size(), 6, "track has six segments")
	assert_eq(track.validate(), PackedStringArray(), "track validates cleanly")
	assert_eq(track.arena_index(), 5, "the womb arena closes the track")

	for i in track.segments.size():
		var seg := track.segments[i]
		assert_eq(seg.id, SEGMENT_IDS[i], "segment %d keeps its fixed id" % i)
		assert_eq(seg.display_name, SEGMENT_NAMES[i], "segment %d keeps its name" % i)
		assert_null(seg.terrain, "segment %s is visual only (no terrain)" % seg.id)
		assert_eq(seg.waves.size(), 0, "segment %s carries no waves" % seg.id)
		assert_eq(seg.boss_arena, i == 5, "only the womb arena is a boss arena")
		assert_gt(seg.sky_top.r, seg.sky_top.b, "segment %s has a deep red sky" % seg.id)
		assert_gt(seg.sky_bottom.r, seg.sky_bottom.b, "segment %s has a deep red sky" % seg.id)
		assert_gt(seg.silhouette.r, seg.silhouette.g, "segment %s has flesh-pink silhouettes" % seg.id)
		assert_gt(seg.silhouette.r, seg.silhouette.b, "segment %s has flesh-pink silhouettes" % seg.id)
		assert_gt(seg.accent.r, 0.8, "segment %s has a hot crimson accent" % seg.id)
		assert_lt(seg.accent.g, 0.3, "segment %s has a hot crimson accent" % seg.id)
		assert_lt(seg.accent.b, 0.3, "segment %s has a hot crimson accent" % seg.id)
		assert_gte(track.layers_of(i).size(), 3, "segment %s has parallax layers" % seg.id)
