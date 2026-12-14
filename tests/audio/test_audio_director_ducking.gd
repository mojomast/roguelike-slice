extends GutTest
## WIRE-DUCK: AudioDirector feeds its hooks to a DuckPlanner so loud, important
## cues duck the music and no channel exceeds its voice cap. The planner clock
## is driven through _process with fixed deltas so the mix is deterministic.

const STEP_S := 1.0 / 60.0


func _director() -> AudioDirector:
	var audio: AudioDirector = add_child_autofree(preload("res://src/audio/audio.tscn").instantiate())
	audio.set_process(false)
	return audio


## Advance the director's planner clock by `seconds` in fixed steps.
func _step(audio: AudioDirector, seconds: float) -> void:
	var left := seconds
	while left > 0.0:
		var dt := minf(left, STEP_S)
		audio._process(dt)
		left -= dt


func _music_bus_db() -> float:
	return AudioServer.get_bus_volume_db(MusicDirector.ensure_bus())


func test_ordinary_sfx_does_not_duck() -> void:
	var audio := _director()
	var before := _music_bus_db()
	assert_eq(AudioDirector.hook_channel("shot"), "sfx")
	assert_eq(AudioDirector.hook_priority("shot"), 0, "ordinary SFX sit below the duck threshold")
	assert_true(audio.play_at_time("shot", 0.0))
	_step(audio, DuckPlanner.ATTACK_S * 2.0)
	assert_almost_eq(_music_bus_db(), before, 0.001, "music stays at its base level")


func test_boss_stinger_ducks_music_then_releases() -> void:
	var audio := _director()
	var before := _music_bus_db()
	assert_eq(AudioDirector.hook_channel("boss_phase"), "boss_stinger")
	assert_true(audio.play_at_time("boss_phase", 0.0))
	_step(audio, DuckPlanner.ATTACK_S * 2.0)
	assert_almost_eq(_music_bus_db(), before + DuckPlanner.DUCK_DB, 0.001,
		"boss stinger lowers the music bus")
	# The stinger stream is shorter than two seconds, so the release completes.
	_step(audio, 2.0)
	assert_almost_eq(_music_bus_db(), before, 0.001, "music returns to its base level")


func test_voice_cap_drops_extra_voices() -> void:
	var audio := _director()
	var cap := DuckPlanner.max_voices("voice")
	assert_eq(cap, 3, "voice channel ships a 3-voice cap")
	assert_eq(AudioDirector.hook_channel("player_die"), "voice")
	assert_eq(AudioDirector.hook_channel("discovery"), "voice")
	var now := 0.0
	for i in cap:
		now += SfxMix.min_gap("player_die") + 0.001
		assert_true(audio.play_at_time("player_die", now), "high-priority voice %d fits" % i)
	var plays_before := audio.plays
	assert_false(audio.play_at_time("discovery", now), "lower-priority voice is dropped at the cap")
	assert_eq(audio.plays, plays_before, "the dropped voice never starts")
	assert_eq(audio.active_voices("discovery", now), 0)
