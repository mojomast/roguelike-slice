extends GutTest


func _director() -> AudioDirector:
	var audio := AudioDirector.new()
	add_child_autofree(audio)
	audio.set_process(false)
	return audio


func _assert_sample(audio: AudioDirector, hook: String, filename: String) -> void:
	var slot := audio._voice_hook.find(hook)
	assert_gte(slot, 0, hook)
	if slot >= 0:
		var stream := audio._pool[slot].stream
		assert_true(stream is AudioStreamWAV)
		assert_eq(stream.resource_path.get_file(), filename)


func test_finale_uses_one_rendered_reward_or_original_fallback() -> void:
	var audio := _director()
	EventBus.overdrive_finished.emit(Vector2.ZERO, 33, &"graviton_well")
	_assert_sample(audio, "finish_graviton_well", "graviton_well__release__v1.wav")
	assert_eq(audio.last_pitch, 1.5)
	assert_eq(audio._voice_budget.active_count_in_tier(VoiceBudget.TIER_REWARD, 0.0), 1)
	audio._process(1.0)
	EventBus.overdrive_finished.emit(Vector2.ZERO, 0, &"thunder_cathedral")
	assert_eq(audio.active_voices("drive_finish", 1.0), 1)
	assert_eq(audio.plays, 2)


func test_denied_finale_does_not_retry_as_synth() -> void:
	var audio := _director()
	audio._voice_budget.set_tier_cap(VoiceBudget.TIER_REWARD, 0)
	EventBus.overdrive_finished.emit(Vector2.ZERO, 1, &"solar_lance")
	assert_eq(audio.plays, 0)
	assert_eq(audio._duck._voices.size(), 0)


func test_weave_plays_one_new_accent_even_when_multiple_layers_change() -> void:
	var audio := _director()
	EventBus.weave_changed.emit("", PackedStringArray(["bounce", "pierce"]), &"")
	_assert_sample(audio, "weave_ricochet", "ricochet__accent__v1.wav")
	assert_eq(audio._voice_budget.active_count_in_tier(VoiceBudget.TIER_MODIFIER, 0.0), 1)
	audio._process(1.0)
	EventBus.weave_changed.emit("", PackedStringArray(["pierce", "bounce"]), &"")
	assert_eq(audio.plays, 1)


func test_charge_ready_edge_plays_once_and_cancel_stays_silent() -> void:
	var audio := _director()
	var system := WeaponSystem.new()
	add_child_autofree(system)
	var wiring := system.charge_wiring
	wiring.tick(0.25, false, true, ChargeWiring.DEFAULT_STAGES, ChargeStageModel.Mode.AUTO_FIRE)
	_assert_sample(audio, "charge_threshold", "solar_lance__charge_threshold__v1.wav")
	audio._process(0.1)
	wiring.tick(0.1, false, true, ChargeWiring.DEFAULT_STAGES, ChargeStageModel.Mode.AUTO_FIRE)
	system.cancel_charge(&"pause")
	assert_eq(audio.plays, 1)
