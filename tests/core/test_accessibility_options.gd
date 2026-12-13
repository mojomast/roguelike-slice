extends GutTest
## AccessibilityOptions: pure colour maths, the game-speed clamp, persistence
## through an injected temp path, and one `changed` emission per real change.

const TEMP := "user://test_accessibility_options.cfg"


func before_each() -> void:
	_wipe()


func after_each() -> void:
	_wipe()


func _wipe() -> void:
	if FileAccess.file_exists(TEMP):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(TEMP))


func test_colorblind_remap_keeps_alpha() -> void:
	var src := Color(0.8, 0.2, 0.3, 0.42)
	var modes: Array[int] = [
		AccessibilityOptions.ColorblindMode.NONE,
		AccessibilityOptions.ColorblindMode.PROTANOPIA,
		AccessibilityOptions.ColorblindMode.DEUTERANOPIA,
		AccessibilityOptions.ColorblindMode.TRITANOPIA,
	]
	for mode in modes:
		var out := AccessibilityOptions.remap_color(src, mode)
		assert_almost_eq(out.a, 0.42, 0.0001, "alpha survives mode %d" % mode)


func test_slow_factor_is_clamped() -> void:
	var opts := AccessibilityOptions.new()
	opts.game_speed = 0.1
	assert_almost_eq(opts.game_speed, AccessibilityOptions.GAME_SPEED_MIN, 0.0001)
	opts.game_speed = 5.0
	assert_almost_eq(opts.game_speed, AccessibilityOptions.GAME_SPEED_MAX, 0.0001)
	opts.game_speed = 0.75
	assert_almost_eq(opts.game_speed, 0.75, 0.0001)


func test_persist_round_trip() -> void:
	var opts := AccessibilityOptions.new()
	opts.colorblind_mode = AccessibilityOptions.ColorblindMode.TRITANOPIA
	opts.high_contrast_bullets = true
	opts.game_speed = 0.5
	opts.hold_to_fire_toggle = true
	opts.flash_reduction = true
	opts.large_hud = true
	assert_eq(opts.save(TEMP), OK)

	var loaded := AccessibilityOptions.new()
	assert_eq(loaded.load(TEMP), OK)
	assert_eq(loaded.colorblind_mode, AccessibilityOptions.ColorblindMode.TRITANOPIA)
	assert_true(loaded.high_contrast_bullets)
	assert_almost_eq(loaded.game_speed, 0.5, 0.0001)
	assert_true(loaded.hold_to_fire_toggle)
	assert_true(loaded.flash_reduction)
	assert_true(loaded.large_hud)


func test_mode_none_is_identity() -> void:
	var c := Color(0.31, 0.62, 0.93, 0.77)
	var out := AccessibilityOptions.remap_color(c, AccessibilityOptions.ColorblindMode.NONE)
	assert_eq(out, c)


func test_changed_signal_fires_once_per_change() -> void:
	var opts := AccessibilityOptions.new()
	watch_signals(opts)
	opts.high_contrast_bullets = true
	assert_signal_emit_count(opts, "changed", 1)
	opts.high_contrast_bullets = true
	assert_signal_emit_count(opts, "changed", 1, "re-setting the same value does not emit")
	opts.large_hud = true
	assert_signal_emit_count(opts, "changed", 2)
