extends GutTest
## TYP-4 contract tests: typing-mode settings live in Settings (a ladder of
## their own, separate from Pew Pressure) and TypingSettings maps a difficulty
## index onto the shipped TypingDifficultyDef resources.

const TMP_PATH := "user://test_typing_settings.cfg"

var _settings: Settings
var _old_path: String
var _old_difficulty: int
var _old_segments: bool
var _old_speed: float
var _old_text_scale: float


func before_each() -> void:
	_settings = Settings.instance()
	_old_path = _settings.path
	_old_difficulty = _settings.typing_difficulty
	_old_segments = _settings.typing_segments_enabled
	_old_speed = _settings.typing_speed_scale
	_old_text_scale = _settings.typing_text_scale
	_settings.path = TMP_PATH
	if FileAccess.file_exists(TMP_PATH):
		DirAccess.remove_absolute(TMP_PATH)


func after_each() -> void:
	_settings.typing_difficulty = _old_difficulty
	_settings.typing_segments_enabled = _old_segments
	_settings.typing_speed_scale = _old_speed
	_settings.typing_text_scale = _old_text_scale
	_settings.path = _old_path
	if FileAccess.file_exists(TMP_PATH):
		DirAccess.remove_absolute(TMP_PATH)


func test_typing_defaults() -> void:
	var fresh := Settings.new()
	fresh.path = TMP_PATH
	assert_eq(fresh.load(), ERR_FILE_NOT_FOUND, "a missing file keeps the defaults")
	assert_eq(fresh.typing_difficulty, 2, "typing difficulty defaults to medium")
	assert_eq(fresh.typing_difficulty, Settings.DEFAULT_TYPING_DIFFICULTY)
	assert_true(fresh.typing_segments_enabled, "typing segments default on")
	assert_eq(fresh.typing_segments_enabled, Settings.DEFAULT_TYPING_SEGMENTS)
	assert_almost_eq(fresh.typing_speed_scale, 1.0, 0.0001, "typing speed defaults to 1.0x")
	assert_almost_eq(fresh.typing_speed_scale, Settings.DEFAULT_TYPING_SPEED, 0.0001)
	assert_almost_eq(fresh.typing_text_scale, 1.0, 0.0001, "typing text defaults to 1.0x")
	assert_almost_eq(fresh.typing_text_scale, Settings.DEFAULT_TYPING_TEXT_SCALE, 0.0001)
	assert_eq(Settings.TYPING_DIFFICULTY_MAX, 3, "the ladder tops out at hard")


func test_typing_values_are_clamped() -> void:
	var fresh := Settings.new()
	fresh.typing_difficulty = 9
	assert_eq(fresh.typing_difficulty, Settings.TYPING_DIFFICULTY_MAX, "high difficulty clamps to hard")
	fresh.typing_difficulty = -4
	assert_eq(fresh.typing_difficulty, 0, "low difficulty clamps to super easy")
	fresh.typing_speed_scale = 9.0
	assert_almost_eq(fresh.typing_speed_scale, 1.5, 0.0001, "fast speed clamps to 1.5x")
	fresh.typing_speed_scale = 0.1
	assert_almost_eq(fresh.typing_speed_scale, 0.5, 0.0001, "slow speed clamps to 0.5x")
	fresh.typing_text_scale = 9.0
	assert_almost_eq(fresh.typing_text_scale, 1.5, 0.0001, "big text clamps to 1.5x")
	fresh.typing_text_scale = 0.2
	assert_almost_eq(fresh.typing_text_scale, 1.0, 0.0001, "small text clamps to 1.0x")
	fresh.typing_segments_enabled = false
	assert_false(fresh.typing_segments_enabled, "segments can be switched off")


func test_typing_settings_roundtrip_through_save_and_load() -> void:
	var fresh := Settings.new()
	fresh.path = TMP_PATH
	fresh.typing_difficulty = 3
	fresh.typing_segments_enabled = false
	fresh.typing_speed_scale = 1.25
	fresh.typing_text_scale = 1.4
	assert_eq(fresh.save(), OK, "the settings file saves")

	var loaded := Settings.new()
	loaded.path = TMP_PATH
	assert_eq(loaded.load(), OK, "the settings file loads")
	assert_eq(loaded.typing_difficulty, 3, "typing difficulty round-trips")
	assert_false(loaded.typing_segments_enabled, "typing segments round-trip")
	assert_almost_eq(loaded.typing_speed_scale, 1.25, 0.0001, "typing speed round-trips")
	assert_almost_eq(loaded.typing_text_scale, 1.4, 0.0001, "typing text scale round-trips")


func test_profile_loads_for_every_difficulty() -> void:
	for i in TypingSettings.DIFFICULTY_IDS.size():
		var profile := TypingSettings.profile_for(i)
		assert_not_null(profile, "difficulty %d loads a profile" % i)
		if profile == null:
			continue
		assert_eq(profile.id, TypingSettings.DIFFICULTY_IDS[i],
			"difficulty %d is %s" % [i, TypingSettings.DIFFICULTY_IDS[i]])
		assert_eq(profile.display_name, TypingSettings.difficulty_name(i),
			"difficulty %d shows its display name" % i)


func test_difficulty_index_is_clamped() -> void:
	var low := TypingSettings.profile_for(-1)
	var high := TypingSettings.profile_for(99)
	assert_not_null(low, "a negative index still loads a profile")
	assert_not_null(high, "an oversized index still loads a profile")
	if low != null:
		assert_eq(low.id, &"super_easy", "a negative index clamps to super easy")
	if high != null:
		assert_eq(high.id, &"hard", "an oversized index clamps to hard")
	assert_eq(TypingSettings.difficulty_name(-5), "Super Easy", "the name clamps low")
	assert_eq(TypingSettings.difficulty_name(42), "Hard", "the name clamps high")
	assert_eq(TypingSettings.difficulty_name(0), "Super Easy")
	assert_eq(TypingSettings.difficulty_name(1), "Easy")
	assert_eq(TypingSettings.difficulty_name(2), "Medium")
	assert_eq(TypingSettings.difficulty_name(3), "Hard")


func test_changed_signal_fires_on_typing_setting() -> void:
	var fresh := Settings.new()
	var changed := [0]
	fresh.changed.connect(func() -> void: changed[0] = int(changed[0]) + 1)
	fresh.typing_difficulty = 1
	assert_eq(int(changed[0]), 1, "changing typing_difficulty emits changed")
	fresh.typing_difficulty = 1
	assert_eq(int(changed[0]), 1, "an unchanged difficulty stays quiet")
	fresh.typing_segments_enabled = false
	assert_eq(int(changed[0]), 2, "changing typing_segments_enabled emits changed")
	fresh.typing_speed_scale = 1.1
	assert_eq(int(changed[0]), 3, "changing typing_speed_scale emits changed")
	fresh.typing_text_scale = 1.2
	assert_eq(int(changed[0]), 4, "changing typing_text_scale emits changed")
