extends GutTest
## FIX-SHOPHUD: the shop / boon prompt used to collide with the HUD. The
## combo and dash/bomb readouts drew over the prompt title, and the wallet line
## overlapped the prompt body. The HUD now hides those readouts while a prompt
## or the results screen is open, and the prompt moves the wallet above its
## title block.

const VIEWPORT_SIZE := Vector2i(1600, 900)


func _shop_meta() -> RunMeta:
	var run := RunState.new(4)
	var meta := RunMeta.new()
	meta.begin(run, null, UpgradeRegistry.load_dir())
	meta.prepare_shop()
	return meta


func _panel_in_viewport() -> RunMetaPanel:
	var viewport := SubViewport.new()
	viewport.size = VIEWPORT_SIZE
	add_child_autofree(viewport)
	var panel := RunMetaPanel.new()
	viewport.add_child(panel)
	return panel


func _hud() -> Hud:
	return add_child_autofree(Hud.new()) as Hud


func test_hud_hides_combo_while_prompt_open() -> void:
	var hud := _hud()
	assert_true(Hud.feel_readouts_visible(false, false),
		"combo and dash/bomb readouts draw during normal play")
	EventBus.prompt_open_changed.emit(true)
	assert_true(bool(hud.get("_prompt_open")), "the HUD records the open prompt")
	assert_false(Hud.feel_readouts_visible(bool(hud.get("_prompt_open")), bool(hud.get("_results_open"))),
		"combo and dash/bomb readouts are suppressed while the prompt is open")
	EventBus.prompt_open_changed.emit(false)
	assert_true(Hud.feel_readouts_visible(bool(hud.get("_prompt_open")), bool(hud.get("_results_open"))),
		"combo and dash/bomb readouts return after the prompt closes")
	EventBus.state_changed.emit("ended")
	assert_false(Hud.feel_readouts_visible(bool(hud.get("_prompt_open")), bool(hud.get("_results_open"))),
		"the results screen also hides the readouts")
	EventBus.state_changed.emit("playing")


func test_wallet_does_not_overlap_prompt_text() -> void:
	var panel := _panel_in_viewport()
	var meta := _shop_meta()
	panel.show_prompt(meta, "shop")
	for _frame in 4:
		await get_tree().process_frame
	var wallet := panel.get("_wallet") as Label
	var title := panel.get("_title") as Label
	var body := panel.get("_body") as Label
	assert_not_null(wallet)
	assert_true(wallet.visible, "the wallet stays visible while the prompt is open")
	var wallet_rect := wallet.get_global_rect()
	assert_false(wallet_rect.intersects(title.get_global_rect()),
		"wallet %s must not overlap the title %s" % [wallet_rect, title.get_global_rect()])
	assert_false(wallet_rect.intersects(body.get_global_rect()),
		"wallet %s must not overlap the body %s" % [wallet_rect, body.get_global_rect()])


func test_wallet_visible_during_play() -> void:
	var panel := _panel_in_viewport()
	var meta := _shop_meta()
	panel.show_wallet(meta)
	await get_tree().process_frame
	var wallet := panel.get("_wallet") as Label
	assert_true(wallet.visible, "the wallet shows during normal play")
	assert_eq(wallet.position, RunMetaPanel.WALLET_PLAY_POS,
		"the wallet keeps its normal play position")
	panel.show_prompt(meta, "shop")
	panel.close_prompt()
	panel.show_wallet(meta)
	assert_eq(wallet.position, RunMetaPanel.WALLET_PLAY_POS,
		"closing a prompt restores the normal play position")
