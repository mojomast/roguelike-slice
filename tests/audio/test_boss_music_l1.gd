extends GutTest
## MUS-BOSS-L1: the Level 1 "Neon Reef" boss loop is an original neon-synthwave
## cue in data/music/, rendered from tools/music/boss_l1_score.py.

const CUE_PATH := "res://data/music/boss_neon_synthwave.tres"


func test_boss_l1_music_def_loads() -> void:
	var md := load(CUE_PATH) as MusicDef
	assert_not_null(md, "boss_neon_synthwave.tres loads")
	assert_true(md is MusicDef)
	assert_eq(md.id, &"boss_neon_synthwave")
	assert_eq(md.kind, &"loop")
	assert_eq(md.art_style, "neon_synthwave")


func test_boss_l1_stream_is_a_looping_ogg() -> void:
	var md := load(CUE_PATH) as MusicDef
	assert_not_null(md)
	assert_not_null(md.stream, "cue has a stream")
	assert_true(md.stream is AudioStreamOggVorbis, "stream is Ogg Vorbis")
	assert_true(md.is_loop(), "MusicDef is a loop")
	var ogg := md.stream as AudioStreamOggVorbis
	assert_true(ogg.loop, "the OGG is imported with loop enabled")
	assert_almost_eq(ogg.loop_offset, 0.0, 0.001, "the whole file loops")


func test_boss_l1_loop_length_matches_bpm_and_bars() -> void:
	var md := load(CUE_PATH) as MusicDef
	assert_not_null(md)
	var expected := md.bars * md.beats_per_bar * 60.0 / md.bpm
	assert_almost_eq(md.stream.get_length(), expected, expected * 0.03,
		"stream length is within 3 percent of bars*beats*60/bpm")
