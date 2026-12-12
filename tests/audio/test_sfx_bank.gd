extends GutTest
## SPP-2 SFX: every hook ships a rendered sound, the director mixes on the SFX
## bus with per-hook voice caps and pitch jitter, and the SPP-2 events play
## their sounds. Uses play_at_time() so voice lifetimes need no audio device.


func _director() -> AudioDirector:
	var audio := AudioDirector.new()
	add_child_autofree(audio)
	return audio


func test_every_hook_ships_a_rendered_override() -> void:
	var audio := _director()
	for hook in AudioDirector.hook_names():
		var path := "%s/%s.ogg" % [AudioDirector.OVERRIDE_DIR, hook]
		assert_true(ResourceLoader.exists(path), "%s is rendered" % path)
		assert_is(audio.stream_for(hook), AudioStreamOggVorbis, "%s plays the rendered file" % hook)


func test_rendered_sounds_are_short_enough() -> void:
	var audio := _director()
	for hook: String in ["shot", "laser", "hit", "graze", "shard", "ricochet", "ui_move"]:
		assert_lt(audio.stream_for(hook).get_length(), 0.1, "%s is a short, frequent sound" % hook)
	assert_lt(audio.stream_for("explode_big").get_length(), 1.6, "explode_big stays around a second")


func test_new_events_play_their_sounds() -> void:
	var audio := _director()
	var before := audio.plays
	EventBus.fusion_discovered.emit(&"supernova")
	EventBus.essence_infused.emit(&"kinetic", Vector2(10, 20))
	EventBus.new_best.emit(12345, "standard")
	EventBus.elite_spawned.emit(Vector2(300, 200))
	assert_eq(audio.plays - before, 4, "discovery, essence, new_best and elite each played")


func test_voice_caps_hold_for_every_hook() -> void:
	var audio := _director()
	var now := 100.0
	for hook in AudioDirector.hook_names():
		var cap := SfxMix.max_voices(hook)
		for i in cap + 3:
			now += SfxMix.min_gap(hook) + 0.001
			assert_true(audio.play_at_time(hook, now), "%s play %d" % [hook, i])
			assert_lte(audio.active_voices(hook, now), cap, "%s stays within %d voices" % [hook, cap])
		now += 5.0


func test_capped_hook_steals_its_own_oldest_voice() -> void:
	var audio := _director()
	var cap := SfxMix.max_voices("explode_big")
	assert_eq(cap, 2)
	for i in 4:
		audio.play_at_time("explode_big", 10.0 + i * 0.2)
	assert_eq(audio.active_voices("explode_big", 10.6), cap, "four booms, two voices")
	assert_true(audio.play_at_time("crit", 10.61), "other hooks still get a voice")
	assert_eq(audio.active_voices("explode_big", 10.61), cap)


func test_throttle_drops_rapid_repeats_and_unknown_hooks() -> void:
	var audio := _director()
	assert_true(audio.play_at_time("shot", 1.0))
	assert_false(audio.play_at_time("shot", 1.0 + SfxMix.min_gap("shot") * 0.5), "too soon")
	assert_true(audio.play_at_time("shot", 1.0 + SfxMix.min_gap("shot") + 0.001))
	assert_false(audio.play_at_time("not_a_hook", 2.0), "unknown hooks only warn")
	assert_eq(audio.plays, 2)


func test_pitch_jitter_stays_within_bounds() -> void:
	var audio := _director()
	for hook in AudioDirector.hook_names():
		var j := SfxMix.pitch_jitter(hook)
		assert_lte(j, 0.1, "%s jitter stays subtle" % hook)
		var lo := 10.0
		var hi := 0.0
		for i in 200:
			var p := audio.jittered_pitch(hook, 1.2)
			lo = minf(lo, p)
			hi = maxf(hi, p)
		assert_gte(lo, 1.2 * (1.0 - j) - 0.0001, "%s low bound" % hook)
		assert_lte(hi, 1.2 * (1.0 + j) + 0.0001, "%s high bound" % hook)
		if j > 0.0:
			assert_gt(hi - lo, 0.0, "%s varies" % hook)
	assert_eq(audio.jittered_pitch("win", 1.0), 1.0, "stingers stay in tune")
	assert_eq(audio.jittered_pitch("shot", 10.0), 4.0, "clamped to the player's range")


func test_played_pitch_includes_jitter() -> void:
	var audio := _director()
	audio.play_at_time("hit", 5.0, 1.5)
	var j := SfxMix.pitch_jitter("hit")
	assert_between(audio.last_pitch, 1.5 * (1.0 - j), 1.5 * (1.0 + j))


func test_sfx_bus_exists_after_ready() -> void:
	var audio := _director()
	assert_gte(AudioServer.get_bus_index(SfxMix.BUS), 0, "SFX bus created")
	var players := 0
	for child in audio.get_children():
		if child is AudioStreamPlayer:
			players += 1
			assert_eq((child as AudioStreamPlayer).bus, SfxMix.BUS)
	assert_eq(players, AudioDirector.POOL_SIZE)
