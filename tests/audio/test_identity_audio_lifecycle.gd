extends GutTest


func _director() -> AudioDirector:
	var audio := AudioDirector.new()
	add_child_autofree(audio)
	audio.set_process(false)
	return audio


func _cue(phase: String, family: String = "solar_lance", fields: Dictionary = {}) -> void:
	var fact := {"phase": phase, "archetype_id": family}
	fact.merge(fields)
	EventBus.weapon_audio_requested.emit(fact)


func _sustain(audio: AudioDirector, revision: int = 0) -> void:
	_cue("build", "solar_lance", {"slot": 0, "revision": revision})
	_cue("charge_start")
	_cue("charge_sustain")
	assert_eq(audio.owned_loop_count(), 1)


func test_all_live_families_use_authored_streams_and_bounded_build_layers() -> void:
	var audio := _director()
	for family: StringName in WeaponAudioProfile.ARCHETYPE_IDS:
		audio._process(2.0)
		var mods := PackedStringArray(["continuous", "burst", "shatter"])
		_cue("build", "archetype_" + String(family), {"element_ids": [&"burn"], "modifier_ids": mods})
		mods[0] = "ricochet"
		var before := audio.profile_plays
		_cue("attack", family)
		assert_eq(audio.profile_plays - before, 6, String(family))
		for key: String in [String(family) + ":body", String(family) + ":tail",
				"element_burn:element", "beam:accent", "split:accent"]:
			assert_eq(audio.active_voices(key, audio._duck_now), 1, key)
		var hook := audio._weapon.bank.hook_for(family, "attack")
		var slot := audio._voice_hook.find(hook)
		assert_gte(slot, 0, hook)
		if slot >= 0:
			var stream := audio._pool[slot].stream
			assert_true(stream is AudioStreamWAV)
			assert_true(stream.resource_path.get_file().begins_with(String(family) + "__attack__v"))
		_cue("impact", family)
		assert_eq(audio.profile_plays - before, 8)
		assert_eq(audio.active_voices("element_burn:accent", audio._duck_now), 1)
		_cue("impact", family)
		assert_eq(audio.profile_plays - before, 8, "contact burst coalesces")


func test_charge_edges_hold_real_loop_until_accepted_release() -> void:
	var audio := _director()
	_cue("charge_sustain")
	assert_eq(audio.owned_loop_count(), 0)
	_sustain(audio)
	var stream := audio._pool[audio._loop_slot].stream as AudioStreamWAV
	assert_eq(stream.loop_mode, AudioStreamWAV.LOOP_FORWARD)
	assert_gt(stream.loop_end, 0)
	var original := load(WeaponAudioProfile.authored_path(&"solar_lance", &"charge_sustain", 1)) as AudioStreamWAV
	assert_eq(original.loop_mode, AudioStreamWAV.LOOP_DISABLED)
	_cue("charge_threshold")
	audio._process(90.0)
	for phase: String in ["charge_start", "charge_sustain", "charge_threshold"]:
		_cue(phase)
	assert_eq(audio.profile_plays, 3)
	assert_eq(audio._voice_budget.active_count(90.0), 1)
	assert_eq(audio.owned_profile_voice_count(90.0), 1)
	_cue("release", "solar_lance", {"perfect": true})
	assert_eq(audio.owned_loop_count(), 0)
	assert_eq(audio.last_profile_layer, &"overload")
	EventBus.sound_requested.emit("archetype_solar_lance_overload", 1.0)
	assert_eq(audio.profile_plays, 4, "Solar overload replaces release and shares the legacy key")
	_sustain(audio)
	_cue("release")
	assert_eq(audio.owned_loop_count(), 0)
	assert_eq(audio.last_profile_layer, &"release")


func test_retirement_boundaries_never_make_release_or_restart_on_late_sustain() -> void:
	var audio := _director()
	for reason: String in ["cancel", "pause", "modal", "typing", "death", "tunnel", "return",
			"replace", "swap", "sector", "run_end", "run_start", "close", "exit"]:
		audio._process(2.0)
		_sustain(audio, 2)
		var before := audio.profile_plays
		match reason:
			"pause": EventBus.pause_toggled.emit(true)
			"modal": EventBus.prompt_open_changed.emit(true)
			"typing": EventBus.typing_segment_started.emit(&"words")
			"death": EventBus.player_died.emit(Vector2.ZERO, 1)
			"tunnel": EventBus.tunnel_camera_changed.emit(0.1, false)
			"return": EventBus.tunnel_camera_changed.emit(0.0, false)
			"replace": _cue("build", "solar_lance", {"revision": 2, "signature": "new"})
			"swap": EventBus.weapon_rack_changed.emit(1, "", "", 0.0)
			"sector": EventBus.sector_cleared.emit(1)
			"run_end": EventBus.run_ended.emit(false, {})
			"run_start": EventBus.run_started.emit(7)
			"exit": remove_child(audio)
			_: _cue(reason)
		assert_eq(audio.owned_loop_count(), 0, reason)
		assert_eq(audio.owned_profile_voice_count(audio._duck_now), 0, reason)
		assert_eq(audio.profile_plays, before, reason)
		if reason == "exit":
			break
		if reason in ["pause", "modal", "typing"]:
			_cue("charge_start")
			_cue("charge_sustain")
			EventBus.pause_toggled.emit(false)
			EventBus.prompt_open_changed.emit(false)
			EventBus.typing_segment_ended.emit(&"words", {})
		_cue("charge_sustain")
		assert_eq(audio.profile_plays, before, "no stale sustain: " + reason)


func test_stale_build_and_charge_edges_cannot_cancel_new_owner() -> void:
	var audio := _director()
	_sustain(audio, 3)
	_cue("build", "solar_lance", {"revision": 3})
	_cue("build", "mirror_engine", {"revision": 2})
	_cue("release", "solar_lance", {"revision": 2})
	_cue("cancel", "solar_lance", {"slot": 1})
	assert_eq(audio.owned_loop_count(), 1)
	assert_eq(audio.profile_plays, 2)
	_cue("build", "solar_lance", {"revision": 4})
	assert_eq(audio.owned_loop_count(), 0)


func test_parked_build_requires_new_edges_and_stage_three_overloads_once() -> void:
	var audio := _director()
	_sustain(audio, 5)
	EventBus.weapon_rack_changed.emit(1, "", "", 0.0)
	_cue("build", "blood_bloom", {"slot": 1})
	EventBus.weapon_rack_changed.emit(0, "", "", 0.0)
	assert_eq(audio.owned_loop_count(), 0)
	_cue("charge_start")
	_cue("charge_sustain")
	assert_eq(audio.owned_loop_count(), 1)
	var before := audio.profile_plays
	for stage in [1, 1, 2, 1, 3]:
		audio._process(0.1)
		_cue("charge_threshold", "solar_lance", {"stage": stage})
	assert_eq(audio.profile_plays - before, 3)
	EventBus.sound_requested.emit("archetype_solar_lance_overload", 1.0)
	_cue("release", "solar_lance", {"stage": 3})
	assert_eq(audio.profile_plays - before, 4)
	assert_eq(audio.owned_loop_count(), 0)
	_cue("cancel", "solar_lance", {"reason": "replace"})
	_sustain(audio, 0)


func test_live_mix_shares_real_pool_protects_warnings_and_denials_leave_variation_untouched() -> void:
	var audio := _director()
	_sustain(audio)
	for family: StringName in WeaponAudioProfile.ARCHETYPE_IDS:
		_cue("attack", family, {"modifier_ids": ["split", "chain"]})
		_cue("impact", family)
		_cue("reflect", family)
		assert_lte(audio._voice_budget.active_count(0.0), 24)
	assert_eq(audio.owned_loop_count(), 1)
	assert_true(audio.play_at_time("boss_warning", 0.0))
	assert_true(audio.play_at_time("player_die", 0.0))
	for family: StringName in WeaponAudioProfile.ARCHETYPE_IDS:
		_cue("attack", family)
	assert_eq(audio.active_voices("boss_warning", 0.0), 1)
	assert_eq(audio.active_voices("player_die", 0.0), 1)
	assert_eq(audio._pool.size(), 24)
	audio._voice_budget.max_voices = 2
	audio.retire_archetype_audio()
	var state := audio._rng.state
	var before := audio.profile_plays
	var label := audio.last_profile_variation
	_cue("attack", "storm_harvester", {"modifier_ids": ["returning"]})
	assert_eq(audio.profile_plays, before)
	assert_eq(audio.last_profile_variation, label)
	assert_eq(audio._rng.state, state)
	assert_eq(audio._voice_budget.active_count(0.0), 2)


func test_explicit_reflection_named_evolution_synergy_and_finale() -> void:
	var audio := _director()
	EventBus.sound_requested.emit("archetype_mirror_engine_capture", 1.15)
	_cue("reflect", "mirror_engine", {"perfect": true})
	assert_eq(audio.profile_plays, 1)
	assert_eq(audio.last_pitch, 1.15)
	_cue("reflect", "phase_guillotine")
	assert_eq(audio.last_pitch, 1.0)
	for phase: String in ["evolution", "synergy"]:
		var named: Dictionary = WeaponAudioProfile.MANIFEST.data[phase + "_cues"]
		for id: String in named:
			audio._process(2.0)
			var cue: Dictionary = named[id]
			_cue(phase, cue.recipe, {"modifier_ids": [id]})
			assert_eq(audio.last_profile_layer, StringName(phase), id)
			assert_eq(audio.last_profile_variation, int(cue.variation), id)
			assert_eq(audio.active_voices(cue.recipe + ":" + phase, audio._duck_now), 1)
	for family: StringName in WeaponAudioProfile.ARCHETYPE_IDS:
		audio._process(2.0)
		var before := audio.plays
		_cue("build", family)
		_cue("overdrive", family)
		EventBus.overdrive_finished.emit(Vector2.ZERO, 1, family)
		assert_eq(audio.plays - before, 1, family)
		assert_eq(audio.last_profile_layer, &"release")
		assert_eq(audio.last_profile_variation, 1)
		assert_eq(audio._voice_budget.active_count_in_tier(VoiceBudget.TIER_REWARD, audio._duck_now), 1)


func test_audition_matches_python_and_manifest() -> void:
	# tools/sfx/audition_export.py build_events, same arguments.
	var events := AuditionPlan.build_events("archetype_solar_lance",
		["burn", "returning", "perfect_reflect"], 4, "single", 19)
	var labels: Array[int] = []
	for event: Dictionary in events:
		labels.append(int(event.variation))
	assert_eq(labels, [2, 1, 1, 1, 2, 1, 2, 2, 1, 1, 1, 1, 1])
	assert_eq(events[6].recipe, "element_burn")
	assert_eq(events[6].layer, "accent")
	assert_eq(AuditionPlan.build_events("solar_lance", ["unknown"], 1, "single", 7).size(), 0)
	for file: Dictionary in WeaponAudioProfile.MANIFEST.data.files:
		var path := WeaponAudioProfile.authored_path(file.recipe, file.layer, int(file.variation))
		assert_eq(path.get_file(), file.file)
		assert_true(ResourceLoader.exists(path), path)


func test_dense_preview_matches_python_admissions_and_limited_mix() -> void:
	var events := AuditionPlan.build_events("solar_lance", ["split", "chain", "ricochet"],
		4, "dense_combat", 99)
	var report := AuditionPlayback.plan(events, 2.0)
	# tools/sfx/audition_export.py plan_report, same arguments.
	assert_eq(report.played, 281)
	assert_eq(report.coalesced, 149)
	assert_eq(report.denied, 90)
	assert_lte(report.max_voices, 24)
	var stream := AuditionPlayback.render(report, WeaponAudioProfile.ASSET_DIR)
	assert_not_null(stream)
	assert_gt(report.peak, 0.5)
	assert_lte(report.peak, db_to_linear(-1.0))
