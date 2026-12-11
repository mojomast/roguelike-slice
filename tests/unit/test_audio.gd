extends GutTest


func test_synth_length_matches_notes() -> void:
	var wav := SfxSynth.make([[0.0, 440.0, 440.0, 0.1], [0.1, 880.0, 880.0, 0.1]])
	var expected_frames := int(0.2 * SfxSynth.MIX_RATE) + 1
	assert_eq(wav.data.size(), expected_frames * 2)
	assert_eq(wav.format, AudioStreamWAV.FORMAT_16_BITS)


func test_synth_is_not_silent() -> void:
	var wav := SfxSynth.make([[0.0, 440.0, 440.0, 0.1]])
	var peak := 0
	for i in range(0, wav.data.size(), 2):
		peak = maxi(peak, absi(wav.data.decode_s16(i)))
	assert_gt(peak, 1000)


func test_director_builds_every_hook() -> void:
	var dir: AudioDirector = load("res://src/audio/audio.tscn").instantiate()
	add_child_autofree(dir)
	for hook in AudioDirector.hook_names():
		assert_true(dir.has_hook(hook), "hook %s" % hook)


func test_unknown_hook_warns_but_does_not_crash() -> void:
	var dir: AudioDirector = load("res://src/audio/audio.tscn").instantiate()
	add_child_autofree(dir)
	dir.play("definitely_not_a_hook")
	assert_false(dir.has_hook("definitely_not_a_hook"))
