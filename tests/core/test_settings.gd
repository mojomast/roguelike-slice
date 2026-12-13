extends GutTest
## Settings defaults stay in their documented ranges, every setter clamps, and a
## save/load round trip restores the values. Every test points `path` at a temp
## file, so the player's real user://settings.cfg is never read or written.

const TEMP := "user://test_settings_tst15.cfg"

const GORE_LOW := 0
const GORE_HIGH := 3
const TYPING_DIFFICULTY_LOW := 0
const TYPING_DIFFICULTY_HIGH := 3
const TYPING_SPEED_LOW := 0.5
const TYPING_SPEED_HIGH := 1.5
const TYPING_TEXT_LOW := 1.0
const TYPING_TEXT_HIGH := 1.5


func before_each() -> void:
	_wipe()


func after_each() -> void:
	_wipe()


func _wipe() -> void:
	if FileAccess.file_exists(TEMP):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(TEMP))


func _fresh() -> Settings:
	var s := Settings.new()
	s.path = TEMP
	return s


func test_settings_defaults_are_in_range() -> void:
	var s := _fresh()
	assert_between(s.master_volume, 0.0, 1.0)
	assert_between(s.sfx_volume, 0.0, 1.0)
	assert_between(s.music_volume, 0.0, 1.0)
	assert_between(s.screen_shake, 0.0, 1.0)
	assert_between(float(s.gore_intensity), float(GORE_LOW), float(GORE_HIGH))
	assert_between(float(s.typing_difficulty), float(TYPING_DIFFICULTY_LOW), float(TYPING_DIFFICULTY_HIGH))
	assert_between(s.typing_speed_scale, TYPING_SPEED_LOW, TYPING_SPEED_HIGH)
	assert_between(s.typing_text_scale, TYPING_TEXT_LOW, TYPING_TEXT_HIGH)
	assert_false(s.reduced_motion_enabled)
	assert_false(s.crt)
	assert_true(s.auto_fire)
	assert_true(s.typing_segments_enabled)


func test_settings_float_setters_clamp_to_zero_and_one() -> void:
	var s := _fresh()
	s.master_volume = -3.0
	assert_eq(s.master_volume, 0.0)
	s.master_volume = 9.0
	assert_eq(s.master_volume, 1.0)
	s.sfx_volume = -0.1
	assert_eq(s.sfx_volume, 0.0)
	s.sfx_volume = 1.1
	assert_eq(s.sfx_volume, 1.0)
	s.music_volume = -1.0
	assert_eq(s.music_volume, 0.0)
	s.music_volume = 2.0
	assert_eq(s.music_volume, 1.0)
	s.screen_shake = -2.0
	assert_eq(s.screen_shake, 0.0)
	s.screen_shake = 4.0
	assert_eq(s.screen_shake, 1.0)


func test_settings_int_setters_clamp_to_documented_bounds() -> void:
	var s := _fresh()
	s.gore_intensity = -5
	assert_eq(s.gore_intensity, GORE_LOW)
	s.gore_intensity = 99
	assert_eq(s.gore_intensity, GORE_HIGH)
	s.typing_difficulty = -5
	assert_eq(s.typing_difficulty, TYPING_DIFFICULTY_LOW)
	s.typing_difficulty = 99
	assert_eq(s.typing_difficulty, TYPING_DIFFICULTY_HIGH)


func test_settings_typing_scale_setters_clamp() -> void:
	var s := _fresh()
	s.typing_speed_scale = 0.1
	assert_eq(s.typing_speed_scale, TYPING_SPEED_LOW)
	s.typing_speed_scale = 9.0
	assert_eq(s.typing_speed_scale, TYPING_SPEED_HIGH)
	s.typing_text_scale = 0.1
	assert_eq(s.typing_text_scale, TYPING_TEXT_LOW)
	s.typing_text_scale = 9.0
	assert_eq(s.typing_text_scale, TYPING_TEXT_HIGH)


func test_settings_changed_emits_once_per_real_change() -> void:
	var s := _fresh()
	watch_signals(s)
	s.master_volume = 0.25
	assert_signal_emit_count(s, "changed", 1)
	s.master_volume = 0.25
	assert_signal_emit_count(s, "changed", 1, "same value stays quiet")
	s.master_volume = 5.0
	assert_signal_emit_count(s, "changed", 2, "clamped change still notifies")
	s.gore_intensity = 3
	assert_signal_emit_count(s, "changed", 2, "already at the clamped value stays quiet")


func test_settings_save_load_round_trip_restores_values() -> void:
	var s := _fresh()
	s.master_volume = 0.4
	s.sfx_volume = 0.6
	s.music_volume = 0.2
	s.screen_shake = 0.3
	s.reduced_motion_enabled = true
	s.crt = true
	s.auto_fire = false
	s.gore_intensity = 1
	s.typing_difficulty = 3
	s.typing_segments_enabled = false
	s.typing_speed_scale = 0.75
	s.typing_text_scale = 1.25
	assert_eq(s.save(), OK)
	var q := _fresh()
	assert_eq(q.load(), OK)
	assert_almost_eq(q.master_volume, 0.4, 0.0001)
	assert_almost_eq(q.sfx_volume, 0.6, 0.0001)
	assert_almost_eq(q.music_volume, 0.2, 0.0001)
	assert_almost_eq(q.screen_shake, 0.3, 0.0001)
	assert_true(q.reduced_motion_enabled)
	assert_true(q.crt)
	assert_false(q.auto_fire)
	assert_eq(q.gore_intensity, 1)
	assert_eq(q.typing_difficulty, 3)
	assert_false(q.typing_segments_enabled)
	assert_almost_eq(q.typing_speed_scale, 0.75, 0.0001)
	assert_almost_eq(q.typing_text_scale, 1.25, 0.0001)


func test_settings_load_missing_file_keeps_current_values() -> void:
	var s := _fresh()
	s.master_volume = 0.5
	var err := s.load()
	assert_ne(err, OK, "a missing file reports an error")
	assert_almost_eq(s.master_volume, 0.5, 0.0001, "in-memory values survive a failed load")
