extends GutTest
## MUS-STAGE-L3: level 3 "Crimson Vein" has its own blood-flesh stage loop
## instead of borrowing Iron Lattice's. The cue is a whole-file looping OGG cut
## to exactly its tempo and bar count.

const CUE_PATH := "res://data/music/stage_blood_flesh.tres"
const LEVEL_PATH := "res://data/levels/level_3.tres"
const IRON_LATTICE_PATH := "res://data/music/stage_hardsurface_pixel.tres"


func _cue() -> MusicDef:
	var res: MusicDef = load(CUE_PATH)
	assert_not_null(res, "cue loads")
	return res


func test_stage_l3_music_def_loads() -> void:
	var cue := _cue()
	assert_true(cue is MusicDef, "stage blood flesh is a MusicDef")
	assert_eq(cue.id, &"stage_blood_flesh")
	assert_eq(cue.kind, &"loop")
	assert_true(cue.is_loop())
	assert_eq(cue.art_style, "blood_flesh")
	assert_eq(cue.validate(), PackedStringArray(), "cue data is valid")


func test_stage_l3_stream_is_a_looping_ogg() -> void:
	var cue := _cue()
	assert_not_null(cue.stream)
	assert_true(cue.stream is AudioStreamOggVorbis, "stream is an Ogg Vorbis")
	var ogg := cue.stream as AudioStreamOggVorbis
	assert_true(ogg.loop, "the imported OGG loops the whole file")
	assert_almost_eq(cue.loop_offset, 0.0, 0.001, "loop starts at the file top")


func test_stage_l3_loop_length_matches_bpm_and_bars() -> void:
	var cue := _cue()
	var expected := cue.bars * cue.beats_per_bar * 60.0 / cue.bpm
	var length := cue.stream.get_length()
	assert_almost_eq(length, expected, expected * 0.03, "stream is cut to whole bars")
	assert_almost_eq(length, cue.musical_length(), expected * 0.03)


func test_level3_uses_its_own_stage_track() -> void:
	var level: LevelDef = load(LEVEL_PATH)
	assert_not_null(level, "level 3 loads")
	assert_eq(level.music.id, &"stage_blood_flesh", "level 3 plays Crimson Vein")
	var lattice: MusicDef = load(IRON_LATTICE_PATH)
	assert_ne(level.music.stream, lattice.stream, "not Iron Lattice's stream")
