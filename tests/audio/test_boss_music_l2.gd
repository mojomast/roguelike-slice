extends GutTest
## MUS-BOSS-L2: level 2 ("Iron Lattice") gets its own boss loop, a
## hard-surface pixel NES march that loops like every other MusicDef cue.

const DEF_PATH := "res://data/music/boss_hardsurface_pixel.tres"
const MUSIC_ID := &"boss_hardsurface_pixel"
const ART_STYLE := "hardsurface_pixel"
const BPM := 164.0
const BARS := 40
const BEATS_PER_BAR := 4


func _def() -> MusicDef:
	var cue := load(DEF_PATH) as MusicDef
	assert_not_null(cue, "boss L2 MusicDef loads")
	return cue


func test_boss_l2_music_def_loads() -> void:
	var cue := _def()
	if cue == null:
		return
	assert_eq(cue.id, MUSIC_ID)
	assert_eq(cue.kind, &"loop")
	assert_true(cue.is_loop())
	assert_eq(cue.art_style, ART_STYLE)
	assert_eq(cue.bpm, BPM)
	assert_eq(cue.bars, BARS)
	assert_eq(cue.beats_per_bar, BEATS_PER_BAR)
	assert_false(cue.hold_queue)
	assert_eq(cue.validate(), PackedStringArray(), "cue validates")


func test_boss_l2_stream_is_a_looping_ogg() -> void:
	var cue := _def()
	if cue == null:
		return
	assert_not_null(cue.stream)
	assert_true(cue.stream is AudioStreamOggVorbis, "stream is an imported OGG")
	var ogg := cue.stream as AudioStreamOggVorbis
	assert_not_null(ogg)
	assert_true(cue.is_loop(), "the cue is a loop")
	assert_true(ogg.loop, "the imported OGG loops the whole file")
	assert_almost_eq(cue.loop_offset, 0.0, 0.0001)


func test_boss_l2_loop_length_matches_bpm_and_bars() -> void:
	var cue := _def()
	if cue == null:
		return
	var expected := BARS * BEATS_PER_BAR * 60.0 / BPM
	assert_almost_eq(cue.musical_length(), expected, 0.001)
	assert_almost_eq(cue.stream.get_length(), expected, expected * 0.03,
		"stream length is cut to whole bars at the cue tempo")
