extends GutTest
## Title sequence, intro cinematic and the Fusion Core HUD.


func test_intro_is_skipped_for_the_bot_and_skip_flag() -> void:
	assert_false(TitleScreen.should_play_intro({"autoplay": true}))
	assert_false(TitleScreen.should_play_intro({"skip_intro": true}))


func test_cli_parses_skip_intro() -> void:
	assert_true(bool(CliArgs.parse(PackedStringArray(["--skip-intro"])).skip_intro))
	assert_false(bool(CliArgs.parse(PackedStringArray()).skip_intro))


func test_cinematic_runs_to_the_end_and_hands_off() -> void:
	var intro: IntroCinematic = add_child_autofree(IntroCinematic.new())
	watch_signals(intro)
	assert_true(IntroCinematic.played, "plays once per boot")
	for i in int(IntroCinematic.DURATION * 10.0) + 2:
		intro._process(0.1)
	assert_signal_emitted(intro, "finished")


func test_any_key_skips_the_cinematic() -> void:
	var intro: IntroCinematic = add_child_autofree(IntroCinematic.new())
	watch_signals(intro)
	var key := InputEventKey.new()
	key.keycode = KEY_ENTER
	key.pressed = true
	intro._input(key)
	assert_signal_emitted(intro, "finished")
	assert_false(intro.visible)


func test_title_logo_is_the_new_name() -> void:
	var title: TitleScreen = add_child_autofree(preload("res://src/ui/title_screen.tscn").instantiate())
	assert_eq(title.title.text, "SHOTTY PEW PEW 2")
	assert_eq(ProjectSettings.get_setting("application/config/name"), "Shotty Pew Pew 2")


func test_title_logo_sequence_reveals_the_prompt() -> void:
	var title: TitleScreen = add_child_autofree(preload("res://src/ui/title_screen.tscn").instantiate())
	title.visible = true
	title._process(0.1)
	assert_eq(title.prompt.modulate.a, 0.0, "prompt waits for the logo to land")
	for i in 30:
		title._process(0.1)
	assert_gt(title.prompt.modulate.a, 0.0)


func test_fusion_hud_tracks_the_core_and_ignitions() -> void:
	var hud: FusionHud = add_child_autofree(FusionHud.new())
	EventBus.fusion_changed.emit(PackedStringArray(["beam", "split", "blast"]), PackedStringArray(["Double"]),
		&"prism_cannon")
	assert_eq(hud.essences.size(), 3)
	assert_eq(hud.recipe.id, &"prism_cannon")
	EventBus.fusion_ignited.emit(&"prism_cannon", Vector2(100, 100))
	assert_gt(hud.get("_ignite_t"), 0.0)
	EventBus.fusion_changed.emit(PackedStringArray(["kinetic"]), PackedStringArray(), &"")
	assert_null(hud.recipe)
