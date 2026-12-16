extends GutTest
## AUDIO-GAIN: measure the Music bus itself. Drive both directors on one clock
## so attack, death expiry and release don't depend on a real audio device.

const AUDIO := preload("res://src/audio/audio.tscn")
const PAUSE_MENU := preload("res://src/ui/pause_menu.tscn")
const STEP := 1.0 / 60.0
const STINGER := DuckPlanner.DUCK_DB
const DEATH := MusicDirector.DUCK_DB
const BUSES := [Settings.MASTER_BUS, Settings.SFX_BUS, Settings.MUSIC_BUS]

var _saved_settings: Settings
var _saved_db: Dictionary[StringName, float] = {}
var _saved_mute: Dictionary[StringName, bool] = {}
var _settings: Settings
var _fixture: Node
var _audio: AudioDirector
var _music: MusicDirector
var _bus: int
var _cue_length: float


func before_each() -> void:
	_saved_db.clear()
	_saved_mute.clear()
	for bus: StringName in BUSES:
		var idx := AudioServer.get_bus_index(bus)
		if idx >= 0:
			_saved_db[bus] = AudioServer.get_bus_volume_db(idx)
			_saved_mute[bus] = AudioServer.is_bus_mute(idx)
	_saved_settings = Settings._instance
	_settings = Settings.new()
	_settings.path = "user://test_music_gain_restoration.cfg"
	_settings.music_volume = 0.5
	Settings._instance = _settings
	_fixture = Node.new()
	add_child(_fixture)
	_audio = AUDIO.instantiate() as AudioDirector
	_fixture.add_child(_audio)
	_music = _audio.get_node("Music") as MusicDirector
	_audio.set_process(false)
	_music.set_process(false)
	_cue_length = _audio.stream_for("boss_phase").get_length()
	_bus = AudioServer.get_bus_index(MusicDirector.BUS)
	_expect_gain(0.0, "configured base at startup")


func after_each() -> void:
	# Exit callbacks may write gain too. Finish them before restoring globals.
	_fixture.free()
	Settings._instance = _saved_settings
	if _saved_settings != null:
		_saved_settings.apply_audio()
	for bus: StringName in BUSES:
		var idx := AudioServer.get_bus_index(bus)
		if _saved_db.has(bus):
			AudioServer.set_bus_volume_db(idx, _saved_db[bus])
			AudioServer.set_bus_mute(idx, _saved_mute[bus])
		elif idx >= 0:
			AudioServer.remove_bus(idx)


func _advance(seconds: float) -> void:
	for frame in ceili(seconds / STEP):
		if is_instance_valid(_audio):
			_audio._process(STEP)
		if is_instance_valid(_music):
			_music._process(STEP)


func _expect_gain(offset: float, phase: String) -> void:
	var expected := linear_to_db(_settings.music_volume) + offset
	assert_false(AudioServer.is_bus_mute(_bus), phase)
	assert_almost_eq(AudioServer.get_bus_volume_db(_bus), expected, 0.001, phase)


func _volume(value: float) -> void:
	_settings.music_volume = value
	_settings.apply_audio()


func _stinger() -> void:
	EventBus.sound_requested.emit("boss_phase", 1.0)
	_advance(DuckPlanner.ATTACK_S)


func _overlap() -> void:
	EventBus.player_died.emit(Vector2.ZERO, 2)
	_advance(0.8)
	_stinger()
	_expect_gain(DEATH + STINGER, "both ducks active")


func _finish() -> void:
	_advance(_cue_length + DuckPlanner.RELEASE_S + MusicDirector.DUCK_TIME)
	_expect_gain(0.0, "after all releases")


func _typing_cues() -> void:
	var before := _audio.plays
	EventBus.typing_segment_started.emit(&"gain_probe")
	EventBus.typing_mistake.emit(1, "a", "b")
	EventBus.typing_letter.emit(1, 0, "a")
	EventBus.typing_word_completed.emit(1, "a", 1, Vector2.ZERO)
	EventBus.typing_combo_changed.emit(1, 1)
	EventBus.typing_phrase_completed.emit(1, "a")
	assert_eq(_audio.plays - before, 5, "all five typing cues admitted")


func test_repeated_typing_events_and_cues_alone_leave_gain_unchanged() -> void:
	for cycle in 3:
		_typing_cues()
		_advance(0.1)
		_expect_gain(0.0, "during typing")
		EventBus.typing_segment_ended.emit(&"gain_probe", {})
		_expect_gain(0.0, "leaving typing")
		_finish()


func test_pause_menu_typing_speed_change_during_stinger_preserves_gain() -> void:
	var menu := PAUSE_MENU.instantiate() as PauseMenu
	_fixture.add_child(menu)
	await get_tree().process_frame # Flush the menu's deferred startup apply.
	for speed: float in [1.25, 1.0]:
		_typing_cues()
		_stinger()
		_expect_gain(STINGER, "typing with stinger")
		menu.typing_speed_slider.value = speed
		assert_almost_eq(_settings.typing_speed_scale, speed, 0.001)
		assert_eq(_settings.music_volume, 0.5)
		_expect_gain(STINGER, "unrelated settings change during stinger")
		EventBus.typing_segment_ended.emit(&"gain_probe", {})
		_finish()


func test_death_releases_first_without_accumulating_gain() -> void:
	for cycle in 2:
		_overlap()
		_advance(0.2)
		_expect_gain(STINGER, "death expired during stinger")
		_finish()


func test_stinger_releases_first_without_leaving_a_stale_duck() -> void:
	EventBus.sound_requested.emit("boss_phase", 1.0)
	_advance(_cue_length - 0.2)
	_expect_gain(STINGER, "stinger before death")
	EventBus.player_died.emit(Vector2.ZERO, 2)
	_expect_gain(STINGER + DEATH, "death during stinger")
	_advance(0.2 + DuckPlanner.RELEASE_S + 0.1)
	_expect_gain(DEATH, "stinger released during death")
	_finish()


func test_lower_raise_and_reapply_volume_while_both_ducks_are_active() -> void:
	_overlap()
	_volume(0.25)
	_expect_gain(DEATH + STINGER, "lower slider")
	_settings.apply_audio()
	_expect_gain(DEATH + STINGER, "same settings applied twice")
	_volume(0.75)
	_expect_gain(DEATH + STINGER, "raise slider")
	_advance(0.2)
	_expect_gain(STINGER, "new base after death expires")
	_finish()


func test_mute_survives_release_and_unmute_respects_remaining_ducks() -> void:
	_overlap()
	_volume(0.0)
	assert_true(AudioServer.is_bus_mute(_bus))
	_advance(0.2)
	assert_true(AudioServer.is_bus_mute(_bus), "still muted after death")
	_volume(0.25)
	_expect_gain(STINGER, "unmute while stinger still plays")
	_volume(0.0)
	_advance(_cue_length + DuckPlanner.RELEASE_S)
	assert_true(AudioServer.is_bus_mute(_bus), "still muted after stinger")
	_volume(0.75)
	_expect_gain(0.0, "unmute after release")


func test_repeated_death_refresh_keeps_stinger_and_extends_only_one_duck() -> void:
	_overlap()
	for lives in [1, 0]:
		EventBus.player_died.emit(Vector2.ZERO, lives)
		_expect_gain(DEATH + STINGER, "refresh death without stacking")
		_advance(0.15)
		_expect_gain(DEATH + STINGER, "past initial death expiry")
	_finish()


func test_removing_music_director_leaves_only_the_stinger() -> void:
	_overlap()
	_music.free()
	_expect_gain(STINGER, "music director removed")
	_finish()


func test_removing_audio_director_leaves_only_the_death_duck() -> void:
	_music.reparent(_fixture) # Otherwise freeing Audio also frees its Music child.
	_overlap()
	_audio.free()
	_expect_gain(DEATH, "audio director removed")
	_finish()


func test_freeing_audio_scene_mid_overlap_restores_current_base_immediately() -> void:
	_overlap()
	_audio.free()
	_expect_gain(0.0, "whole audio scene removed")
