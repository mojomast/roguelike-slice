extends GutTest


class RecordingBudget:
	extends VoiceBudgetProbe.TrackedBudget
	var requests: Array[Dictionary] = []

	func request(hook: String, tier: int, now_s: float, key: String,
			length_s: float = -1.0) -> Dictionary:
		requests.append({"hook": hook, "tier": tier, "now_s": now_s, "key": key})
		return super.request(hook, tier, now_s, key, length_s)


func _director() -> AudioDirector:
	var audio := AudioDirector.new()
	add_child_autofree(audio)
	audio.set_process(false)
	return audio


func test_director_routes_every_sfx_through_the_voice_budget() -> void:
	var audio := _director()
	var budget := RecordingBudget.new()
	audio._voice_budget = budget
	var hooks := audio._streams.keys()
	hooks.sort()
	var now := 10.0
	for value in hooks:
		var hook := String(value)
		assert_true(VoiceBudgetProbe.HOOK_TIERS.has(hook), "%s has a tier" % hook)
		assert_true(audio.play_at_time(hook, now), "%s keeps its sparse-traffic play" % hook)
		now += 5.0
	assert_eq(audio.plays, hooks.size(), "every sparse request starts one voice")
	assert_eq(budget.requests.size(), hooks.size(), "every hook reaches the same budget")
	assert_eq(audio._voice_budget, budget, "the director keeps one budget instance")
	for i in hooks.size():
		var hook := String(hooks[i])
		var request: Dictionary = budget.requests[i]
		assert_eq(String(request["hook"]), hook)
		assert_eq(int(request["tier"]), VoiceBudgetProbe.tier_for(hook), "%s uses its mapped tier" % hook)
		assert_eq(String(request["key"]), hook, "%s coalesces by hook" % hook)
	assert_false(audio.play_at_time("not_a_hook", now), "unknown hooks still do not play")
	assert_eq(budget.requests.size(), hooks.size(), "unknown hooks never allocate a budget voice")
	assert_eq(VoiceBudgetProbe.tier_for("boss_warning"), VoiceBudget.TIER_CRITICAL_WARNING)
	assert_eq(VoiceBudgetProbe.tier_for("player_die"), VoiceBudget.TIER_PLAYER_DAMAGE)
	assert_eq(VoiceBudgetProbe.tier_for("reflect"), VoiceBudget.TIER_REWARD)
	assert_eq(VoiceBudgetProbe.tier_for("charge_complete"), VoiceBudget.TIER_REWARD)
	assert_eq(VoiceBudgetProbe.tier_for("shot"), VoiceBudget.TIER_WEAPON_IDENTITY)
	assert_eq(VoiceBudgetProbe.tier_for("fusion_ignite"), VoiceBudget.TIER_MODIFIER)
	assert_eq(VoiceBudgetProbe.tier_for("hit"), VoiceBudget.TIER_ROUTINE_IMPACT)
	assert_eq(VoiceBudgetProbe.tier_for("graze"), VoiceBudget.TIER_COSMETIC)
	assert_eq(VoiceBudgetProbe.tier_for("not_a_hook"), VoiceBudget.TIER_ROUTINE_IMPACT)


func test_critical_warnings_survive_dense_combat() -> void:
	var audio := _director()
	audio._voice_budget.max_voices = 4
	for hook in ["shot", "fusion_absorb", "hit", "graze"]:
		assert_true(audio.play_at_time(hook, 20.0), "%s fills the dense mix" % hook)
	assert_eq(audio._voice_budget.active_count(20.0), 4)
	var stolen_slot := audio._voice_hook.find("graze")
	assert_gte(stolen_slot, 0, "the cosmetic voice has a pool slot")
	var before := audio.plays
	assert_true(audio.play_at_time("boss_warning", 20.0), "the warning steals a cosmetic voice")
	assert_eq(audio.plays, before + 1)
	assert_eq(audio._voice_budget.active_count(20.0), 4, "the global cap still holds")
	assert_eq(audio._voice_budget.active_count_in_tier(VoiceBudget.TIER_CRITICAL_WARNING, 20.0), 1)
	assert_eq(audio.active_voices("boss_warning", 20.0), 1)
	assert_eq(audio.active_voices("graze", 20.0), 0, "the stolen cosmetic voice is retired")
	var warning_slot := audio._voice_hook.find("boss_warning")
	assert_ne(warning_slot, stolen_slot, "the free slot starts the warning while the stolen slot fades")
	assert_eq(audio._voice_hook[stolen_slot], "", "the stolen slot is logically retired immediately")
	var fade: Tween = audio._fade_tweens[stolen_slot]
	assert_not_null(fade, "a stolen player fades instead of clicking")
	assert_true(fade.is_running())
	assert_gt(SfxMix.STEAL_FADE_S, 0.0)
	assert_lte(SfxMix.STEAL_FADE_S, 0.03)
	assert_lte(SfxMix.STEAL_SILENCE_DB, -40.0)
	await get_tree().create_timer(SfxMix.STEAL_FADE_S * 2.0).timeout
	await get_tree().process_frame
	assert_false(audio._pool[stolen_slot].playing, "the fade stops the stolen player")
	assert_eq(audio._pool[warning_slot].stream, audio.stream_for("boss_warning"))
	assert_true(audio._pool[warning_slot].playing)
	assert_eq(audio._voice_hook[warning_slot], "boss_warning")


func test_rapid_repeats_coalesce_and_default_mix_is_unchanged() -> void:
	var audio := _director()
	var first_time := 30.0
	assert_true(audio.play_at_time("ricochet", first_time))
	var first_id := audio._voice_budget_id[0]
	var first_pitch := audio.last_pitch
	var rng_state := audio._rng.state
	var second_time := first_time + SfxMix.min_gap("ricochet") + 0.0000005
	assert_false(audio.play_at_time("ricochet", second_time),
		"a repeat just outside the legacy gap folds into the coalescing window")
	assert_eq(audio.plays, 1, "a coalesced repeat starts no player")
	assert_eq(audio.active_voices("ricochet", second_time), 1)
	assert_eq(audio._voice_budget.coalesced_count_for(first_id), 1)
	assert_eq(audio.last_pitch, first_pitch, "a coalesced repeat does not roll pitch")
	assert_eq(audio._rng.state, rng_state, "a coalesced repeat leaves the audio RNG untouched")
	assert_true(audio.play_at_time("ricochet", first_time + 0.041),
		"a repeat beyond the coalescing window starts normally")
	assert_eq(audio.plays, 2)
	assert_eq(AudioDirector.POOL_SIZE, VoiceBudget.DEFAULT_MAX_VOICES)
	assert_eq(SfxMix.max_voices("ricochet"), 3)
	assert_almost_eq(SfxMix.min_gap("ricochet"), 0.04, 0.000001)
	assert_almost_eq(SfxMix.gain_db("ricochet"), -2.0, 0.000001)
	assert_almost_eq(SfxMix.BASE_DB, -6.0, 0.000001)
	assert_almost_eq(audio._pool[0].volume_db,
		SfxMix.BASE_DB + SfxMix.gain_db("ricochet"), 0.000001, "the shipped gain is unchanged")
