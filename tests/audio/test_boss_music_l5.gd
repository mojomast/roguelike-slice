extends GutTest
## MUS-BOSS-L5: the level 5 "Marrow Engine" biomech boss loop.

const PATH := "res://data/music/boss_biomech.tres"


func _def() -> MusicDef:
	return load(PATH) as MusicDef


func test_boss_l5_music_def_loads() -> void:
	var def := _def()
	assert_not_null(def, "boss_biomech.tres loads")
	assert_true(def is MusicDef)
	assert_eq(def.id, &"boss_biomech")
	assert_eq(def.kind, &"loop")
	assert_eq(def.art_style, "biomech")
	assert_ne(def.display_name, "")
	assert_not_null(def.stream)


func test_boss_l5_stream_is_a_looping_ogg() -> void:
	var def := _def()
	assert_true(def.is_loop(), "the cue is a loop")
	assert_true(def.stream is AudioStreamOggVorbis, "the stream is Vorbis")
	var ogg := def.stream as AudioStreamOggVorbis
	assert_true(ogg.loop, "the imported OGG loops")
	assert_almost_eq(def.loop_offset, 0.0, 0.0001)


func test_boss_l5_loop_length_matches_bpm_and_bars() -> void:
	var def := _def()
	var expected := def.bars * def.beats_per_bar * 60.0 / def.bpm
	var length := def.stream.get_length()
	assert_almost_eq(length, expected, expected * 0.03, "stream is cut to whole bars")
	assert_gte(length, 45.0, "the boss loop is long enough not to grate")
