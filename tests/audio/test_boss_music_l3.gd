extends GutTest
## MUS-BOSS-L3: level 3 "Vein Choir" boss loop. The cue is an original
## blood-flesh piece in data/music/, a whole-file looping OGG cut to exactly
## its tempo and bar count.

const CUE_PATH := "res://data/music/boss_blood_flesh.tres"


func _cue() -> MusicDef:
	var res: MusicDef = load(CUE_PATH)
	assert_not_null(res, "cue loads")
	return res


func test_boss_l3_music_def_loads() -> void:
	var cue := _cue()
	assert_true(cue is MusicDef, "boss blood flesh is a MusicDef")
	assert_eq(cue.id, &"boss_blood_flesh")
	assert_eq(cue.kind, &"loop")
	assert_true(cue.is_loop())
	assert_eq(cue.art_style, "blood_flesh")
	assert_eq(cue.validate(), PackedStringArray(), "cue data is valid")


func test_boss_l3_stream_is_a_looping_ogg() -> void:
	var cue := _cue()
	assert_not_null(cue.stream)
	assert_true(cue.stream is AudioStreamOggVorbis, "stream is an Ogg Vorbis")
	var ogg := cue.stream as AudioStreamOggVorbis
	assert_true(ogg.loop, "the imported OGG loops the whole file")
	assert_almost_eq(cue.loop_offset, 0.0, 0.001, "loop starts at the file top")
	assert_true(cue.is_loop())


func test_boss_l3_loop_length_matches_bpm_and_bars() -> void:
	var cue := _cue()
	var expected := cue.bars * cue.beats_per_bar * 60.0 / cue.bpm
	var length := cue.stream.get_length()
	assert_almost_eq(length, expected, expected * 0.03, "stream is cut to whole bars")
	assert_almost_eq(length, cue.musical_length(), expected * 0.03)
