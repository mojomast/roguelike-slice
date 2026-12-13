extends GutTest
## MUS-BOSS-L4: level 4 "Ink & Bounce" gets its own toon-cel boss loop,
## distinct from the shared boss cue and from the level's stage loop.

const CUE_PATH := "res://data/music/boss_toon_cel.tres"
const EXPECTED_BARS := 36
const EXPECTED_BPM := 176.0


func _cue() -> MusicDef:
	var cue := load(CUE_PATH) as MusicDef
	assert_not_null(cue, "boss_toon_cel.tres loads as a MusicDef")
	return cue


func test_boss_l4_music_def_loads() -> void:
	var cue := _cue()
	if cue == null:
		return
	assert_eq(cue.id, &"boss_toon_cel")
	assert_eq(cue.kind, &"loop")
	assert_true(cue.is_loop(), "kind loop means is_loop()")
	assert_eq(cue.art_style, "toon_cel")
	assert_false(cue.hold_queue, "a boss loop never holds the queue")
	assert_eq(cue.validate(), PackedStringArray(), "the cue data validates")
	assert_eq(cue.bpm, EXPECTED_BPM)
	assert_eq(cue.bars, EXPECTED_BARS)


func test_boss_l4_stream_is_a_looping_ogg() -> void:
	var cue := _cue()
	if cue == null:
		return
	assert_not_null(cue.stream, "the cue has a stream")
	assert_true(cue.stream is AudioStreamOggVorbis, "the stream is an imported OGG")
	var ogg := cue.stream as AudioStreamOggVorbis
	if ogg == null:
		return
	assert_true(ogg.loop, "the OGG imports with loop enabled")
	assert_almost_eq(ogg.loop_offset, 0.0, 0.001, "the whole file loops")
	assert_true(cue.is_loop(), "the MusicDef loops the whole stream")


func test_boss_l4_loop_length_matches_bpm_and_bars() -> void:
	var cue := _cue()
	if cue == null:
		return
	assert_gt(cue.bars, 0)
	assert_gt(cue.bpm, 0.0)
	var expected := cue.bars * cue.beats_per_bar * 60.0 / cue.bpm
	assert_almost_eq(cue.stream.get_length(), expected, expected * 0.03,
		"%s is cut to whole bars at %d bpm" % [cue.id, int(cue.bpm)])
