extends GutTest
## WI-AUDIO-RUNTIME: authored weapon profiles + six first-proof Mirror/Solar
## semantic hooks through the real AudioDirector/VoiceBudget path. Offline
## profile tests are pure metadata; headless runs use the dummy audio driver.

const MANIFEST_PATH := "res://assets/audio/weapons/manifest.json"


func _director() -> AudioDirector:
	var audio := AudioDirector.new()
	add_child_autofree(audio)
	audio.set_process(false)
	return audio


func _authored_manifest_files() -> Dictionary:
	var text: String = FileAccess.get_file_as_string(MANIFEST_PATH)
	assert_ne(text, "", "weapon manifest is present")
	var out: Dictionary = {}
	var parsed: Variant = JSON.parse_string(text)
	if parsed is Dictionary:
		var manifest: Dictionary = parsed as Dictionary
		var files: Array = manifest.get("files", []) as Array
		for raw_entry: Variant in files:
			var entry: Dictionary = raw_entry as Dictionary
			out[String(entry.get("file", ""))] = true
	return out


func test_mirror_and_solar_cues_resolve_distinct_rendered_layers() -> void:
	var audio := _director()
	var seen: Dictionary = {}
	var now := 10.0
	for raw_hook: StringName in WeaponAudioProfile.semantic_hooks():
		var hook: StringName = raw_hook
		var hook_string: String = String(hook)
		assert_true(audio.has_hook(hook_string), "%s loads authored WAV" % hook_string)
		assert_false(AudioDirector.hook_names().has(hook_string),
			"%s is WAV/profile-backed without a fake legacy OGG entry" % hook_string)
		var spec: Dictionary = WeaponAudioProfile.cue_spec(hook)
		var recipe: String = String(spec.get("recipe", ""))
		var layer: String = String(spec.get("layer", ""))
		var pair: String = "%s:%s" % [recipe, layer]
		assert_false(seen.has(pair), "distinct recipe/layer pair for %s" % hook_string)
		seen[pair] = true
		var stream: AudioStream = audio.stream_for(hook_string)
		assert_not_null(stream, "%s has a loaded stream" % hook_string)
		if stream != null:
			assert_true(stream is AudioStreamWAV, "%s is WAV-backed" % hook_string)
		assert_true(audio.play_at_time(hook_string, now, 1.0), "%s accepted" % hook_string)
		var slot: int = audio._voice_hook.find(hook_string)
		assert_gte(slot, 0, "%s has a playing pool slot" % hook_string)
		if slot >= 0:
			var player_stream: AudioStream = audio._pool[slot].stream
			assert_not_null(player_stream)
			if player_stream != null:
				var file: String = player_stream.resource_path.get_file()
				var prefix: String = "%s__%s__v" % [recipe, layer]
				assert_true(file.begins_with(prefix),
					"%s uses authored %s file (got %s)" % [hook_string, prefix, file])
				var version: String = file.trim_prefix(prefix).trim_suffix(".wav")
				assert_true(version == "1" or version == "2",
					"%s uses a 1-based authored variation" % hook_string)
		now += 1.0
	assert_eq(seen.size(), 6, "six distinct Mirror/Solar recipe/layer cues")
	assert_eq(audio.profile_hook_names().size(), 6)
	for raw_hook: Variant in audio._profile_streams.keys():
		var cue: Dictionary = audio._profile_streams[raw_hook] as Dictionary
		assert_false(bool(cue.get("loop", true)), "first-proof profile cues are one-shots")


func test_all_twelve_profiles_resolve_only_authored_filenames() -> void:
	var profiles: WeaponAudioProfile = WeaponAudioProfile.new()
	var authored: Dictionary = _authored_manifest_files()
	assert_gt(authored.size(), 0, "manifest lists authored files")
	var expected_layers: Array = WeaponAudioProfile.LAYER_NAMES
	assert_eq(expected_layers.size(), 14)
	var authored_count := 0
	for raw_id: StringName in WeaponAudioProfile.ARCHETYPE_IDS:
		var archetype_id: StringName = raw_id
		var profile: Dictionary = profiles.profile_for(archetype_id)
		assert_false(profile.is_empty(), "%s resolves" % String(archetype_id))
		assert_eq(StringName(String(profile.get("archetype_id", &""))), archetype_id)
		assert_false(bool(profile.get("loops_enabled", true)), "loops deferred")
		var alias_profile: Dictionary = profiles.profile_for(
			StringName("archetype_" + String(archetype_id)))
		assert_eq(String(alias_profile.get("signature", "")),
			String(profile.get("signature", "")), "archetype_<id> aliases profile")
		var layers: Dictionary = profile.get("layers", {}) as Dictionary
		assert_eq(layers.size(), expected_layers.size(), "%s layers" % String(archetype_id))
		for raw_layer: StringName in expected_layers:
			var layer_name: StringName = raw_layer
			var layer_key: String = String(layer_name)
			assert_true(layers.has(layer_key), "%s:%s present" % [String(archetype_id), layer_key])
			if not layers.has(layer_key):
				continue
			var layer: Dictionary = layers[layer_key] as Dictionary
			assert_false(bool(layer.get("loop_enabled", true)), "loop disabled")
			assert_eq(bool(layer.get("loop", false)), layer_name == WeaponAudioProfile.LOOP_LAYER)
			var expected_vars: Array[int] = WeaponAudioProfile.authored_variations(archetype_id, layer_name)
			var rows: Array = layer.get("variations", []) as Array
			assert_eq(rows.size(), expected_vars.size(), "%s:%s authored variation count" % [
				String(archetype_id), layer_key])
			for raw_row: Variant in rows:
				var row: Dictionary = raw_row as Dictionary
				var path: String = String(row.get("path", ""))
				var file: String = path.get_file()
				var expected_file: String = "%s__%s__v%d.wav" % [
					String(archetype_id), layer_key, int(row.get("variation", 0))]
				assert_eq(file, expected_file)
				assert_true(authored.has(file), "profile path is authored: %s" % file)
				assert_true(ResourceLoader.exists(path), "profile path imported: %s" % path)
				authored_count += 1
		var cues: Dictionary = profile.get("cues", {}) as Dictionary
		for raw_hook: StringName in WeaponAudioProfile.semantic_hooks():
			var hook: StringName = raw_hook
			var spec: Dictionary = WeaponAudioProfile.cue_spec(hook)
			var belongs: bool = StringName(String(spec.get("recipe", &""))) == archetype_id
			assert_eq(cues.has(String(hook)), belongs, "cue ownership for %s" % String(hook))
		for raw_cue: Variant in cues.values():
			var cue: Dictionary = raw_cue as Dictionary
			assert_false(bool(cue.get("loop", true)), "semantic cue one-shot")
			var cue_rows: Array = cue.get("variations", []) as Array
			assert_gt(cue_rows.size(), 0)
			for raw_row: Variant in cue_rows:
				var row: Dictionary = raw_row as Dictionary
				var path: String = String(row.get("path", ""))
				assert_true(authored.has(path.get_file()), "cue path authored: %s" % path)
				assert_true(ResourceLoader.exists(path), "cue path imported: %s" % path)
	assert_eq(authored_count, 12 * 24, "12 families x (14 v1 + 10 v2) authored WAVs")
	assert_true(profiles.profile_for(&"not_an_archetype").is_empty())
	assert_eq(profiles.cache_size(), 12, "aliases reuse canonical cached profiles")


func test_profile_cache_is_bounded_by_signature() -> void:
	var profiles: WeaponAudioProfile = WeaponAudioProfile.new()
	assert_eq(profiles.cache_size(), 0)
	var first: Dictionary = profiles.profile_for(&"mirror_engine", "sig-a", 1)
	assert_false(first.is_empty())
	var first_signature: String = String(first.get("signature", ""))
	var resolutions := profiles.resolution_count()
	var hits := profiles.cache_hit_count()
	var again: Dictionary = profiles.profile_for(&"mirror_engine", "sig-a", 1)
	assert_eq(String(again.get("signature", "")), first_signature)
	assert_eq(profiles.resolution_count(), resolutions, "same signature hits cache")
	assert_eq(profiles.cache_hit_count(), hits + 1)
	var aliased: Dictionary = profiles.profile_for(&"archetype_mirror_engine", "sig-a", 1)
	assert_eq(String(aliased.get("archetype_id", "")), "mirror_engine")
	assert_eq(profiles.resolution_count(), resolutions, "alias reuses canonical signature entry")
	var other_revision: Dictionary = profiles.profile_for(&"mirror_engine", "sig-a", 2)
	assert_ne(String(other_revision.get("signature", "")), first_signature)
	assert_eq(profiles.resolution_count(), resolutions + 1)
	var other_signature: Dictionary = profiles.profile_for(&"mirror_engine", "sig-b", 1)
	assert_ne(String(other_signature.get("signature", "")), first_signature)
	for i in WeaponAudioProfile.MAX_CACHE_ENTRIES + 24:
		profiles.profile_for(&"solar_lance", "flood-%d" % i, i)
	assert_eq(profiles.cache_size(), WeaponAudioProfile.MAX_CACHE_ENTRIES)
	assert_lte(profiles.cache_size(), WeaponAudioProfile.MAX_CACHE_ENTRIES)
	for raw_id: StringName in WeaponAudioProfile.ARCHETYPE_IDS:
		var archetype_id: StringName = raw_id
		assert_false(profiles.profile_for(archetype_id).is_empty())
	assert_lte(profiles.cache_size(), WeaponAudioProfile.MAX_CACHE_ENTRIES)
	var long_signature: String = ""
	for i in WeaponAudioProfile.MAX_SIGNATURE_CHARS + 50:
		long_signature += "x"
	var long_profile: Dictionary = profiles.profile_for(&"blood_bloom", long_signature, 2)
	assert_false(long_profile.is_empty())
	assert_lte(String(long_profile.get("signature_input", "")).length(),
		WeaponAudioProfile.MAX_SIGNATURE_CHARS)
	profiles.clear_cache()
	assert_eq(profiles.cache_size(), 0)


func test_profile_cache_returns_isolated_ownership_copies() -> void:
	var profiles: WeaponAudioProfile = WeaponAudioProfile.new()
	var first: Dictionary = profiles.profile_for(&"mirror_engine", "ownership", 1)
	var hits := profiles.cache_hit_count()
	var second: Dictionary = profiles.profile_for(&"mirror_engine", "ownership", 1)
	assert_eq(profiles.cache_hit_count(), hits + 1, "ownership test exercises cache hit")
	var first_layers: Dictionary = first.get("layers", {}) as Dictionary
	var first_attack: Dictionary = first_layers.get("attack", {}) as Dictionary
	var first_rows: Array = first_attack.get("variations", []) as Array
	assert_eq(first_rows.size(), 2)
	var first_row: Dictionary = first_rows[0] as Dictionary
	first_row["path"] = "res://mutated.wav"
	first_rows.clear()
	first_attack["loop_enabled"] = true
	first_layers.clear()
	first["archetype_id"] = &"mutated"
	first["loops_enabled"] = true
	# Mutating one returned plan must not leak into another caller's copy.
	var second_layers: Dictionary = second.get("layers", {}) as Dictionary
	assert_eq(second_layers.size(), 14, "sibling copy keeps full layer map")
	assert_eq(StringName(String(second.get("archetype_id", &""))), &"mirror_engine")
	assert_false(bool(second.get("loops_enabled", true)))
	var second_attack: Dictionary = second_layers.get("attack", {}) as Dictionary
	var second_rows: Array = second_attack.get("variations", []) as Array
	assert_eq(second_rows.size(), 2)
	assert_eq(String((second_rows[0] as Dictionary).get("path", "")),
		WeaponAudioProfile.authored_path(&"mirror_engine", &"attack", 1))
	# Nor into the private cache on the next hit.
	var third: Dictionary = profiles.profile_for(&"mirror_engine", "ownership", 1)
	var third_layers: Dictionary = third.get("layers", {}) as Dictionary
	assert_eq(third_layers.size(), 14, "cached layer map survives caller mutation")
	var third_attack: Dictionary = third_layers.get("attack", {}) as Dictionary
	assert_false(bool(third_attack.get("loop_enabled", true)))
	var third_rows: Array = third_attack.get("variations", []) as Array
	assert_eq(third_rows.size(), 2)
	assert_eq(String((third_rows[0] as Dictionary).get("path", "")),
		WeaponAudioProfile.authored_path(&"mirror_engine", &"attack", 1))
	assert_false(bool(third.get("loops_enabled", true)))
	assert_eq(StringName(String(third.get("archetype_id", &""))), &"mirror_engine")
	# A resolved cue is also an isolated copy of the cached plan.
	var cue: Dictionary = profiles.resolve_cue(&"archetype_mirror_engine_capture", "ownership-cue", 1)
	var cue_rows: Array = cue.get("variations", []) as Array
	assert_eq(cue_rows.size(), 2)
	var cue_row: Dictionary = cue_rows[0] as Dictionary
	cue_row["path"] = "res://mutated-cue.wav"
	cue_rows.clear()
	cue["layer"] = &"attack"
	var cue_again: Dictionary = profiles.resolve_cue(&"archetype_mirror_engine_capture", "ownership-cue", 1)
	assert_eq(StringName(String(cue_again.get("layer", &""))), &"reflect")
	var again_rows: Array = cue_again.get("variations", []) as Array
	assert_eq(again_rows.size(), 2)
	assert_eq(String((again_rows[0] as Dictionary).get("path", "")),
		WeaponAudioProfile.authored_path(&"mirror_engine", &"reflect", 1))


func test_semantic_cues_are_bounded_by_audio_director_voice_budget() -> void:
	var audio := _director()
	audio._voice_budget.max_voices = 4
	assert_true(audio.play_at_time("player_die", 10.0), "protected damage voice plays")
	assert_true(audio.play_at_time("boss_warning", 10.0), "protected warning voice plays")
	var hooks: Array[StringName] = WeaponAudioProfile.semantic_hooks()
	var accepted := 0
	var now := 10.001
	for i in 18:
		var hook: String = String(hooks[i % hooks.size()])
		if audio.play_at_time(hook, now, 1.0):
			accepted += 1
		now += 0.01
	assert_gt(accepted, 0, "semantic cues are admitted when budget allows")
	assert_eq(audio._voice_budget.active_count_in_tier(
		VoiceBudget.TIER_PLAYER_DAMAGE, 10.05), 1, "player damage tier stays protected")
	assert_eq(audio._voice_budget.active_count_in_tier(
		VoiceBudget.TIER_CRITICAL_WARNING, 10.05), 1, "warning tier stays protected")
	assert_lte(audio._voice_budget.active_count(10.05), 4, "global cap holds")
	assert_gte(audio.owned_profile_voice_count(10.05), 1, "a semantic voice occupies a non-protected slot")
	# Every semantic hook routes with its authored layer tier and hook coalescing key.
	var layering_profiles: Dictionary = {}
	for raw_hook: StringName in WeaponAudioProfile.SEMANTIC_CUES.keys():
		var hook: StringName = raw_hook
		var spec: Dictionary = WeaponAudioProfile.cue_spec(hook)
		var layer: String = String(spec.get("layer", ""))
		var tier: int = SfxMix.authored_layer_tier(layer)
		assert_gte(tier, VoiceBudget.TIER_REWARD)
		assert_lte(tier, VoiceBudget.MAX_TIER)
		layering_profiles[String(hook)] = {"layer": layer, "tier": tier}
	assert_eq(layering_profiles.size(), 6)
	# Rapid repeats of one semantic hook coalesce inside the 40 ms budget window.
	audio.retire_archetype_audio(&"test_reset")
	var repeat_hook := "archetype_mirror_engine_capture"
	assert_true(audio.play_at_time(repeat_hook, 20.0, 1.0))
	var plays_before := audio.plays
	assert_false(audio.play_at_time(repeat_hook, 20.01, 1.0),
		"repeat inside the budget coalescing window folds into the live voice")
	assert_eq(audio.plays, plays_before)
	assert_eq(audio.active_voices(repeat_hook, 20.01), 1)


func test_denied_and_coalesced_profile_requests_leave_rng_untouched() -> void:
	var audio := _director()
	var hook := "archetype_mirror_engine_capture"
	var denied_hook := "archetype_mirror_engine_impact"
	assert_true(audio.play_at_time(hook, 5.0, 1.0))
	var rng_state: int = audio._rng.state
	var plays_before: int = audio.plays
	var profile_plays_before: int = audio.profile_plays
	var variation_before: int = audio.last_profile_variation
	var pitch_before: float = audio.last_pitch
	# Coalesced in-window request (reflect min_gap is 0, so it reaches VoiceBudget).
	assert_false(audio.play_at_time(hook, 5.01, WeaponAudioProfile.PERFECT_CAPTURE_PITCH))
	assert_eq(audio._rng.state, rng_state, "coalesced request does not draw audio RNG")
	assert_eq(audio.plays, plays_before)
	assert_eq(audio.profile_plays, profile_plays_before,
		"coalesced request does not advance accepted variation sequence")
	assert_eq(audio.last_profile_variation, variation_before)
	assert_eq(audio.last_pitch, pitch_before)
	# Denied at its authored tier cap (impact tier 6 has no stealable lower victim).
	assert_eq(SfxMix.authored_layer_tier("impact"), 6)
	audio._voice_budget.set_tier_cap(6, 0)
	assert_false(audio.play_at_time(denied_hook, 5.1, 1.0))
	assert_eq(audio._rng.state, rng_state, "denied request does not draw audio RNG")
	assert_eq(audio.plays, plays_before)
	assert_eq(audio.profile_plays, profile_plays_before,
		"denied request does not advance accepted variation sequence")
	assert_eq(audio.last_profile_variation, variation_before)
	assert_eq(audio.last_pitch, pitch_before)
	audio._voice_budget.set_tier_cap(6, VoiceBudget.TIER_CAPS[6])
	assert_true(audio.play_at_time(hook, 5.2, 1.0), "request after window starts normally")
	assert_eq(audio.plays, plays_before + 1)
	assert_eq(audio.profile_plays, profile_plays_before + 1)
	assert_eq(audio._rng.state, rng_state, "semantic variation/pitch never consumes audio RNG")
	assert_eq(audio._rng.seed, 0x5F7, "audio seed remains unchanged")


func test_perfect_and_nonperfect_capture_are_one_cue_with_explicit_pitch() -> void:
	var audio := _director()
	var hook := "archetype_mirror_engine_capture"
	assert_eq(WeaponAudioProfile.PERFECT_CAPTURE_PITCH, 1.15)
	var plays_before: int = audio.plays
	assert_true(audio.play_at_time(hook, 7.0, 1.0))
	assert_eq(audio.plays, plays_before + 1, "non-perfect capture is one cue")
	assert_almost_eq(audio.last_pitch, 1.0, 0.00001)
	assert_eq(audio.active_voices(hook, 7.0), 1)
	assert_eq(audio.active_voices("perfect_reflect", 7.0), 0)
	assert_eq(audio.active_voices("reflect", 7.0), 0)
	assert_eq(audio.active_voices("cancel", 7.0), 0)
	assert_true(audio.play_at_time(hook, 7.1, WeaponAudioProfile.PERFECT_CAPTURE_PITCH))
	assert_eq(audio.plays, plays_before + 2, "perfect capture is one cue, not a double cue")
	assert_almost_eq(audio.last_pitch, 1.15, 0.00001,
		"explicit capture perfect pitch convention is preserved")
	assert_eq(audio.active_voices(hook, 7.1), 2)
	assert_eq(audio.active_voices("perfect_reflect", 7.1), 0)
	assert_eq(audio.active_voices("cancel", 7.1), 0)
	audio.retire_archetype_audio(&"test_reset")
	var before_event := audio.plays
	EventBus.sound_requested.emit(hook, WeaponAudioProfile.PERFECT_CAPTURE_PITCH)
	assert_eq(audio.plays, before_event + 1, "EventBus capture event plays exactly one cue")
	assert_almost_eq(audio.last_pitch, 1.15, 0.00001)
	assert_eq(audio.active_voices("perfect_reflect", audio._duck_now), 0)
	assert_eq(audio.active_voices("cancel", audio._duck_now), 0)


func test_rack_slot_transition_retires_only_real_swap() -> void:
	var audio := _director()
	var hook := "archetype_mirror_engine_capture"
	assert_true(audio.play_at_time(hook, 15.0, 1.0))
	var plays_before := audio.plays
	# First announcement establishes the active slot; it is not a swap fact.
	EventBus.weapon_rack_changed.emit(0, "mirror", "solar", 0.0)
	assert_eq(audio.active_voices(hook, 15.0), 1, "first announce preserves existing cue")
	assert_eq(audio.owned_profile_voice_count(15.0), 1)
	assert_eq(audio.plays, plays_before)
	# Weave/draft/install refresh announcements keep the same slot.
	EventBus.weapon_rack_changed.emit(0, "mirror", "solar", 0.2)
	EventBus.weapon_rack_changed.emit(0, "mirror", "solar", 0.0)
	assert_eq(audio.active_voices(hook, 15.0), 1, "same-slot refresh preserves valid cue")
	assert_eq(audio.owned_profile_voice_count(15.0), 1)
	assert_eq(audio.plays, plays_before)
	# A real active-slot transition retires owned profile audio without cues.
	EventBus.weapon_rack_changed.emit(1, "mirror", "solar", 0.0)
	assert_eq(audio.active_voices(hook, 15.0), 0, "changed slot retires owned cue")
	assert_eq(audio.owned_profile_voice_count(15.0), 0)
	assert_eq(audio.plays, plays_before)
	assert_true(audio.play_at_time(hook, 15.1, 1.0))
	EventBus.weapon_rack_changed.emit(1, "solar", "mirror", 0.3)
	assert_eq(audio.active_voices(hook, 15.1), 1, "refresh after transition preserves newer cue")


func test_tunnel_phase_boundaries_are_idempotent() -> void:
	var audio := _director()
	var hook := "archetype_mirror_engine_capture"
	assert_true(audio.play_at_time(hook, 18.0, 1.0))
	# Repeated side-phase 0.0 updates are not cancellation frames.
	EventBus.tunnel_camera_changed.emit(0.0, false)
	EventBus.tunnel_camera_changed.emit(0.0, true)
	assert_eq(audio.active_voices(hook, 18.0), 1, "side-phase updates preserve cue")
	# Entering the tunnel boundary (>0) retires once.
	EventBus.tunnel_camera_changed.emit(0.25, false)
	assert_eq(audio.active_voices(hook, 18.0), 0, "tunnel entry boundary retires owned cue")
	# Newly accepted cue after the perspective switch survives blend updates.
	assert_true(audio.play_at_time(hook, 18.2, 1.0))
	var plays_before := audio.plays
	EventBus.tunnel_camera_changed.emit(0.4, false)
	EventBus.tunnel_camera_changed.emit(0.75, false)
	EventBus.tunnel_camera_changed.emit(1.0, false)
	EventBus.tunnel_camera_changed.emit(0.6, true)
	assert_eq(audio.active_voices(hook, 18.2), 1, "intermediate tunnel blends preserve newer cue")
	assert_eq(audio.plays, plays_before)
	# Returning to side (0.0) retires once; repeated 0.0 updates stay idle.
	EventBus.tunnel_camera_changed.emit(0.0, false)
	assert_eq(audio.active_voices(hook, 18.2), 0, "tunnel return boundary retires owned cue")
	assert_true(audio.play_at_time(hook, 18.4, 1.0))
	EventBus.tunnel_camera_changed.emit(0.0, false)
	EventBus.tunnel_camera_changed.emit(0.0, false)
	assert_eq(audio.active_voices(hook, 18.4), 1, "repeated return-side updates preserve newer cue")


func test_cancel_swap_tunnel_and_close_retire_owned_audio() -> void:
	var audio := _director()
	EventBus.weapon_rack_changed.emit(0, "mirror", "solar", 0.0)
	var mirror_hook := "archetype_mirror_engine_capture"
	var solar_hook := "archetype_solar_lance_release"
	var legacy_hook := "shot"
	assert_true(audio.play_at_time(mirror_hook, 12.0, 1.0))
	assert_true(audio.play_at_time(solar_hook, 12.0, 1.0))
	assert_true(audio.play_at_time(legacy_hook, 12.0, 1.0))
	assert_eq(audio.owned_profile_voice_count(12.0), 2)
	assert_eq(audio.owned_loop_count(), 0)
	# Direct cancel/retire: no release/counter emitted; profile voices gone; legacy stays.
	var plays_before := audio.plays
	audio.retire_archetype_audio(&"cancel")
	assert_eq(audio.owned_profile_voice_count(12.0), 0)
	assert_eq(audio.active_voices(mirror_hook, 12.0), 0)
	assert_eq(audio.active_voices(solar_hook, 12.0), 0)
	assert_eq(audio.active_voices("archetype_mirror_engine_counter", 12.0), 0)
	assert_eq(audio.active_voices("archetype_solar_lance_release", 12.0), 0)
	assert_eq(audio.plays, plays_before, "retirement emits no new release/counter cue")
	assert_eq(audio.active_voices(legacy_hook, 12.0), 1, "legacy voice is untouched")
	# A legacy cancel cue is not mistaken for a release/counter/perfect fact.
	assert_true(audio.play_at_time(legacy_hook, 12.1, 1.0))
	assert_true(audio.play_at_time("cancel", 12.1, 1.0))
	assert_eq(audio.owned_profile_voice_count(12.1), 0)
	assert_eq(audio.active_voices(mirror_hook, 12.1), 0)
	assert_eq(audio.active_voices(solar_hook, 12.1), 0)
	# Swap commit retires owned profile one-shots.
	assert_true(audio.play_at_time(mirror_hook, 12.2, 1.0))
	assert_eq(audio.owned_profile_voice_count(12.2), 1)
	plays_before = audio.plays
	EventBus.weapon_rack_changed.emit(1, "mirror", "solar", 0.0)
	assert_eq(audio.owned_profile_voice_count(12.2), 0)
	assert_eq(audio.active_voices(mirror_hook, 12.2), 0)
	assert_eq(audio.plays, plays_before)
	# Tunnel transition / perspective suspend retires owned profile one-shots.
	assert_true(audio.play_at_time(solar_hook, 12.4, 1.0))
	assert_eq(audio.owned_profile_voice_count(12.4), 1)
	plays_before = audio.plays
	EventBus.tunnel_camera_changed.emit(0.5, false)
	assert_eq(audio.owned_profile_voice_count(12.4), 0)
	assert_eq(audio.active_voices(solar_hook, 12.4), 0)
	assert_eq(audio.plays, plays_before)
	# Close retires all owned profile voices and there are no loops to leak.
	assert_true(audio.play_at_time(mirror_hook, 12.6, 1.0))
	assert_eq(audio.owned_profile_voice_count(12.6), 1)
	plays_before = audio.plays
	audio.retire_archetype_audio(&"close")
	assert_eq(audio.owned_profile_voice_count(12.6), 0)
	assert_eq(audio.active_voices(mirror_hook, 12.6), 0)
	assert_eq(audio.plays, plays_before)
	assert_eq(audio.owned_loop_count(), 0)
	assert_eq(audio.active_voices("archetype_solar_lance_overload", 12.6), 0)
	# Generic charge_threshold remains the legacy one-shot, not a sustain loop.
	assert_true(audio.play_at_time("charge_threshold", 12.8, 1.0))
	assert_eq(audio.active_voices("charge_threshold", 12.8), 1)
	assert_eq(audio.owned_loop_count(), 0)
