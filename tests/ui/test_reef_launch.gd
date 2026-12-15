extends GutTest


func test_pilot_controls_do_not_cover_cinematic_or_stage_browser() -> void:
	var title: TitleScreen = add_child_autofree(preload("res://src/ui/title_screen.tscn").instantiate())
	await get_tree().process_frame
	var shell := MetaShell.find_from(title)
	assert_not_null(shell)
	if shell == null:
		return
	var intro := IntroCinematic.new()
	title.intro = intro
	title.add_child(intro)
	shell._process(0.0)
	assert_false(shell.menu_root.visible)
	intro.skip()
	title.intro = null
	title.open_stage_select()
	shell._process(0.0)
	assert_false(shell.menu_root.visible)
	title.stage_select.close()
	shell._process(0.0)
	assert_true(shell.menu_root.visible)
	shell.release_session()
	shell.queue_free()


func test_title_impact_uses_sfx_mix_and_does_not_leak_into_gameplay() -> void:
	var title: TitleScreen = add_child_autofree(preload("res://src/ui/title_screen.tscn").instantiate())
	var sting := title.get("_sting") as AudioStreamPlayer
	assert_eq(sting.bus, SfxMix.BUS)
	assert_gt(sting.stream.get_length(), LaunchLogo.IMPACT)
	sting.play()
	title.hide()
	assert_false(sting.playing)
	var shell := MetaShell.find_from(title)
	if shell != null:
		shell.release_session()
		shell.queue_free()
