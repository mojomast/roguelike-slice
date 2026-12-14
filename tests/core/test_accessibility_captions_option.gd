extends GutTest
## WIRE-CAPTION: the captions accessibility option defaults off, persists
## through the normal accessibility cfg and drives the static accessor.

const TEMP := "user://test_accessibility_captions.cfg"


func before_each() -> void:
	_wipe()
	AccessibilityOptions.live = null


func after_each() -> void:
	_wipe()
	AccessibilityOptions.live = null


func _wipe() -> void:
	if FileAccess.file_exists(TEMP):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(TEMP))


func test_captions_option_round_trips_and_defaults_off() -> void:
	var opts := AccessibilityOptions.new()
	assert_false(opts.captions, "captions default off")
	assert_false(AccessibilityOptions.captions_on(), "no live options means off")
	AccessibilityOptions.live = opts
	assert_false(AccessibilityOptions.captions_on())
	opts.captions = true
	assert_true(AccessibilityOptions.captions_on(), "the static accessor follows the live options")
	assert_eq(opts.save(TEMP), OK)

	var loaded := AccessibilityOptions.new()
	assert_eq(loaded.load(TEMP), OK)
	assert_true(loaded.captions, "the saved captions value round-trips")

	var off := AccessibilityOptions.new()
	off.captions = true
	off.captions = false
	assert_eq(off.save(TEMP), OK)
	var reloaded := AccessibilityOptions.new()
	assert_eq(reloaded.load(TEMP), OK)
	assert_false(reloaded.captions, "off is the default and round-trips as off")
