extends GutTest
## WIRE-CAPTION contract tests: the HUD caption widget is off by default, shows
## resolved StringTable text for boss cues when enabled, expires its queue and
## frees without leaving EventBus connections behind.


func before_each() -> void:
	AccessibilityOptions.live = null


func after_each() -> void:
	AccessibilityOptions.live = null


func _captions_on() -> AccessibilityOptions:
	var opts := AccessibilityOptions.new()
	opts.captions = true
	AccessibilityOptions.live = opts
	return opts


func test_captions_default_off_and_draw_nothing() -> void:
	var label := add_child_autofree(CaptionLabel.new()) as CaptionLabel
	assert_false(AccessibilityOptions.captions_on(), "captions default off")
	EventBus.boss_warning.emit("Core Warden")
	label._process(0.016)
	assert_eq(label.caption_text(), "", "nothing is shown while the option is off")
	assert_false(label.draws_caption(), "the widget draws nothing at all when off")


func test_boss_spawn_shows_caption_when_on() -> void:
	_captions_on()
	var label := add_child_autofree(CaptionLabel.new()) as CaptionLabel
	EventBus.boss_spawned.emit("Core Warden")
	assert_eq(label.caption_text(), "[ALARM] Boss approaching", "the boss cue is captioned")
	assert_true(label.draws_caption(), "the widget draws the active caption")


func test_caption_expires_and_frees_cleanly() -> void:
	_captions_on()
	var baseline := EventBus.boss_spawned.get_connections().size()
	var label := CaptionLabel.new()
	add_child(label)
	assert_eq(EventBus.boss_spawned.get_connections().size(), baseline + 1,
		"the caption label listens for boss spawns while alive")
	EventBus.boss_spawned.emit("Core Warden")
	assert_ne(label.caption_text(), "", "the cue is showing")
	label._process(CaptionQueue.MAX_S + 1.0)
	assert_eq(label.caption_text(), "", "the caption expires and frees the slot")
	label.free()
	assert_false(is_instance_valid(label), "the captions node is freed")
	assert_eq(EventBus.boss_spawned.get_connections().size(), baseline,
		"freeing the widget leaves no signal connection behind")
	EventBus.boss_spawned.emit("Core Warden")
	assert_no_new_orphans("the caption label frees cleanly")
