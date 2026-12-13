extends GutTest
## TST-28: headless-safe coverage for audio helper/data scripts plus three pure
## helpers outside src/audio (run milestones, medal chain, seeded RNG). Nothing
## here opens an audio device or plays a stream; MusicDirector is exercised
## through its data and defaults only.


func test_coverage_file_loads_and_runs() -> void:
	assert_true(true, "coverage test file loads and runs")


# --- SfxMix (pure static mix tables) ---------------------------------------

func test_sfx_mix_known_hooks_return_table_values() -> void:
	assert_almost_eq(SfxMix.gain_db("shot"), -3.0, 0.001)
	assert_almost_eq(SfxMix.gain_db("explode_big"), 1.0, 0.001)
	assert_eq(SfxMix.max_voices("explode_big"), 2)
	assert_eq(SfxMix.max_voices("hit"), 4)
	assert_almost_eq(SfxMix.min_gap("shot"), 0.05, 0.001)
	assert_almost_eq(SfxMix.pitch_jitter("hit"), 0.08, 0.001)


func test_sfx_mix_unknown_hooks_fall_back_to_defaults() -> void:
	assert_almost_eq(SfxMix.gain_db("no_such_hook"), 0.0, 0.001)
	assert_eq(SfxMix.max_voices("no_such_hook"), SfxMix.DEFAULT_VOICES)
	assert_almost_eq(SfxMix.min_gap("no_such_hook"), SfxMix.DEFAULT_GAP, 0.001)
	assert_almost_eq(SfxMix.pitch_jitter("no_such_hook"), 0.0, 0.001)


func test_sfx_mix_bus_and_base_level_are_stable() -> void:
	assert_eq(SfxMix.BUS, &"SFX")
	assert_almost_eq(SfxMix.BASE_DB, -6.0, 0.001)
	assert_gt(SfxMix.DEFAULT_VOICES, 0)
	assert_gt(SfxMix.DEFAULT_GAP, 0.0)


# --- SoundtrackDef (pure resource helpers) --------------------------------

func _make_cue(id: StringName) -> MusicDef:
	var cue := MusicDef.new()
	cue.id = id
	return cue


func test_soundtrack_def_all_cues_dedupes_in_field_order() -> void:
	var st := SoundtrackDef.new()
	var title := _make_cue(&"title")
	var stage := _make_cue(&"stage")
	var style_cue := _make_cue(&"style_only")
	st.title = title
	st.stage = stage
	st.boss = title
	st.by_style = {"neon": stage, "other": style_cue}

	var cues := st.all_cues()
	assert_eq(cues.size(), 3, "duplicate cues appear once")
	assert_eq(cues[0], title, "title field comes first")
	assert_eq(cues[1], stage, "stage field follows")
	assert_eq(cues[2], style_cue, "style-only cue follows the fixed fields")


func test_soundtrack_def_all_cues_skips_missing_and_non_music_values() -> void:
	var st := SoundtrackDef.new()
	assert_true(st.all_cues().is_empty(), "an empty soundtrack has no cues")

	st.by_style = {"bad": 5}
	assert_true(st.all_cues().is_empty(), "non-MusicDef style entries are ignored")


func test_soundtrack_def_for_style_falls_back_to_stage() -> void:
	var st := SoundtrackDef.new()
	var stage := _make_cue(&"stage")
	var neon := _make_cue(&"neon")
	st.stage = stage
	st.by_style = {"neon": neon, "bad": 5}

	assert_eq(st.for_style("neon"), neon, "a known style returns its own loop")
	assert_eq(st.for_style("missing"), stage, "an unknown style returns the stage fallback")
	assert_eq(st.for_style("bad"), stage, "a non-MusicDef entry returns the stage fallback")


# --- MusicDirector (data and defaults only) -------------------------------

func test_music_director_defaults_do_not_touch_audio() -> void:
	var md: MusicDirector = autofree(MusicDirector.new())
	assert_almost_eq(md.crossfade, MusicDirector.DEFAULT_CROSSFADE, 0.001)
	assert_almost_eq(md.layer_fade, MusicDirector.DEFAULT_LAYER_FADE, 0.001)
	assert_eq(md.intensity, MusicDirector.INTENSITY_PAD)
	assert_almost_eq(md.duck_left, 0.0, 0.001)
	assert_null(md.soundtrack, "no soundtrack is assigned before the node enters the tree")
	assert_null(md.current)
	assert_null(md.sting)
	assert_null(md.queued)


func test_music_director_constants_match_music_def_layers() -> void:
	assert_eq(MusicDirector.INTENSITY_PAD, MusicDef.LAYER_PAD)
	assert_eq(MusicDirector.INTENSITY_BASS, MusicDef.LAYER_BASS)
	assert_eq(MusicDirector.INTENSITY_DRUMS, MusicDef.LAYER_DRUMS)
	assert_eq(MusicDirector.INTENSITY_LEAD, MusicDef.LAYER_LEAD)
	assert_lt(MusicDirector.SILENT_DB, MusicDirector.DUCK_DB, "silent sits below the duck level")
	assert_lt(MusicDirector.DUCK_DB, 0.0)
	assert_gt(MusicDirector.DUCK_TIME, 0.0)
	assert_gt(MusicDirector.STING_FADEOUT, 0.0)


func test_music_director_default_soundtrack_loads() -> void:
	assert_true(ResourceLoader.exists(MusicDirector.DEFAULT_SOUNDTRACK))
	var st: SoundtrackDef = load(MusicDirector.DEFAULT_SOUNDTRACK)
	assert_not_null(st)
	assert_not_null(st.stage, "the shipped soundtrack names a stage fallback")
	assert_gt(st.all_cues().size(), 0, "the shipped soundtrack has cues")


# --- BloodMilestones (pure per-run threshold tracker) ---------------------

func test_blood_milestones_unknown_stats_count_as_zero() -> void:
	var milestones := BloodMilestones.new()
	assert_true(milestones.update({}).is_empty(), "an empty summary unlocks nothing")
	assert_true(milestones.update({"blood_litres": 0.0, "other": 999.0}).is_empty(),
		"unrelated stats do not unlock milestones")
	assert_true(milestones.unlocked().is_empty())

	assert_eq(milestones.update({"gibs": 250.0}), ["Gib Collector"],
		"only the gib milestone is reached by a gib-only summary")


func test_blood_milestones_unlocked_returns_a_copy() -> void:
	var milestones := BloodMilestones.new()
	milestones.update({"blood_litres": 25.0})
	var snapshot := milestones.unlocked()
	assert_eq(snapshot, ["First Blood", "Red Tide"])

	snapshot.clear()
	assert_eq(milestones.unlocked().size(), 2, "callers cannot clear the internal list")


func test_blood_milestones_reset_is_idempotent() -> void:
	var milestones := BloodMilestones.new()
	milestones.update({"blood_litres": 1.0})
	milestones.reset()
	milestones.reset()
	assert_true(milestones.unlocked().is_empty())
	assert_eq(milestones.update({"blood_litres": 1.0}), ["First Blood"],
		"a reset tracker can unlock the same milestone in the next run")


# --- MedalChain (pure resource state machine) -----------------------------

func test_medal_chain_next_value_does_not_advance() -> void:
	var chain := MedalChain.new()
	assert_eq(chain.next_value(), 100)
	assert_eq(chain.next_value(), 100, "peeking never moves the chain")
	assert_eq(chain.step, 0)
	assert_eq(chain.collect(), 100)
	assert_eq(chain.step, 1)


func test_medal_chain_custom_and_empty_values() -> void:
	var chain := MedalChain.new()
	chain.values = PackedInt32Array([7, 9])
	var paid: Array[int] = []
	for i in 4:
		paid.append(chain.collect())
	assert_eq(paid, [7, 9, 9, 9], "the last custom value repeats")
	assert_eq(chain.step, 1)

	chain.values = PackedInt32Array()
	assert_eq(chain.next_value(), 0, "no values pays nothing")
	assert_eq(chain.collect(), 0)
	assert_eq(chain.step, 1, "an empty chain does not move its step")


func test_medal_chain_miss_and_reset_restart_the_chain() -> void:
	var chain := MedalChain.new()
	chain.collect()
	chain.collect()
	chain.miss()
	assert_eq(chain.next_value(), 100, "a missed medal restarts at the first value")

	chain.collect()
	chain.reset()
	assert_eq(chain.step, 0)
	assert_eq(chain.collect(), 100)


# --- SeededRng (deterministic helper) -------------------------------------

func test_seeded_rng_chance_handles_certainties() -> void:
	var rng := SeededRng.new(9)
	for i in 200:
		assert_false(rng.chance(0.0), "p=0 never succeeds")
		assert_true(rng.chance(1.0), "p=1 always succeeds")


func test_seeded_rng_pick_and_weighted_pick_empty_inputs() -> void:
	var rng := SeededRng.new(4)
	assert_null(rng.pick([]), "picking from nothing returns null")
	assert_null(rng.weighted_pick([], []), "weighted picking from nothing returns null")
	assert_null(rng.weighted_pick(["a"], [0.0]), "zero total weight returns null")


func test_seeded_rng_shuffled_leaves_input_untouched() -> void:
	var rng := SeededRng.new(12)
	var original := [1, 2, 3, 4, 5]
	var out := rng.shuffled(original)
	assert_eq(original, [1, 2, 3, 4, 5], "the input array is not modified")
	assert_eq(out.size(), original.size())
	var sorted_out := out.duplicate()
	sorted_out.sort()
	assert_eq(sorted_out, [1, 2, 3, 4, 5], "shuffling keeps every element")


func test_seeded_rng_shuffled_is_seed_stable() -> void:
	var first := SeededRng.new(31).shuffled([1, 2, 3, 4, 5, 6])
	var second := SeededRng.new(31).shuffled([1, 2, 3, 4, 5, 6])
	assert_eq(first, second, "the same seed shuffles the same way")
