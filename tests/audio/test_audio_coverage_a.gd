extends GutTest
## TST-17: coverage for src/audio scripts that no other test names.
## Only sfx_synth.gd had no test referencing SfxSynth; its procedural blips are
## pure and need no window, GPU or audio device, so they run headless.


func test_coverage_file_loads_and_runs() -> void:
	assert_true(true)


func test_sfx_synth_make_builds_wav_metadata_and_length() -> void:
	var wav := SfxSynth.make([[0.0, 440.0, 440.0, 0.5]])
	assert_is(wav, AudioStreamWAV)
	assert_eq(wav.format, AudioStreamWAV.FORMAT_16_BITS)
	assert_eq(wav.mix_rate, SfxSynth.MIX_RATE)
	assert_false(wav.stereo)
	var frames := int(0.5 * float(SfxSynth.MIX_RATE)) + 1
	assert_eq(wav.data.size(), frames * 2)
	assert_almost_eq(wav.get_length(), float(frames) / float(SfxSynth.MIX_RATE), 0.0001)


func test_sfx_synth_make_is_deterministic() -> void:
	var notes := [[0.0, 220.0, 880.0, 0.25]]
	var first := SfxSynth.make(notes, "saw", 0.2, 0.6)
	var second := SfxSynth.make(notes, "saw", 0.2, 0.6)
	assert_eq(first.data, second.data, "fixed noise seed makes repeated renders identical")


func test_sfx_synth_wave_shapes_and_noise_change_the_data() -> void:
	var notes := [[0.0, 440.0, 440.0, 0.25]]
	var square := SfxSynth.make(notes, "square", 0.2)
	assert_ne(square.data, SfxSynth.make(notes, "sine", 0.2).data)
	assert_ne(square.data, SfxSynth.make(notes, "saw", 0.2).data)
	assert_ne(square.data, SfxSynth.make(notes, "tri", 0.2).data)
	var dry := SfxSynth.make(notes, "square", 0.2, 0.0)
	var noisy := SfxSynth.make(notes, "square", 0.2, 0.5)
	assert_ne(dry.data, noisy.data, "noise blends into the rendered buffer")


func test_sfx_synth_empty_notes_makes_one_silent_frame() -> void:
	var wav := SfxSynth.make([])
	assert_eq(wav.data.size(), 2)
	assert_eq(wav.data.decode_s16(0), 0)
	assert_almost_eq(wav.get_length(), 1.0 / float(SfxSynth.MIX_RATE), 0.000001)
