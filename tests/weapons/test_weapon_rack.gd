extends GutTest
## Two guns: swap exchanges builds, cooldown holds, the next volley carries
## the element boost, and an old snapshot lands in slot A.


func before_each() -> void:
	WeaveMods.clear_all()


func after_each() -> void:
	WeaveMods.clear_all()
	LayerBalance.forced_scale = -1.0


func test_swap_exchanges_upgrades_essences_and_mods() -> void:
	var run := RunState.new(3)
	var registry := UpgradeRegistry.load_dir()
	run.add_upgrade(registry.get_def(&"rail_driver"))
	run.rack.slots[1].install(registry.get_def(&"extra_ship"))
	var core := FusionCore.new()
	core.infuse(&"burn")
	WeaveMods.slot(&"bleed_barb")
	assert_true(run.rack.commit_swap(core, "Sun Lance"))
	WeaponRack.rebind(run)
	assert_eq(run.rack.active, 1)
	assert_eq(run.rules().i("extra_lives"), 1)
	assert_false(run.upgrade_ids.has(&"rail_driver"))
	assert_eq(core.infused.size(), 0)
	assert_eq(run.rack.slots[0].summary, "Sun Lance")
	assert_true(run.rack.slots[0].infused.has(&"burn"))
	assert_true(run.rack.slots[0].manual.has(&"bleed_barb"))
	assert_eq(run.rack.bonus_volleys, 1)
	assert_false(run.rack.commit_swap(core, ""), "cooldown blocks a second swap")
	run.rack.cooldown = 0.0
	assert_true(run.rack.commit_swap(core, ""))
	WeaponRack.rebind(run)
	assert_eq(run.rack.active, 0)
	assert_true(run.upgrade_ids.has(&"rail_driver"))
	assert_eq(run.rules().s("laser_weapon"), "rail")


func test_swap_cooldown_ticks_down() -> void:
	var rack := WeaponRack.new()
	var core := FusionCore.new()
	assert_true(rack.commit_swap(core, ""))
	rack.tick(WeaponRack.SWAP_COOLDOWN - 0.01)
	assert_false(rack.can_swap())
	rack.tick(0.02)
	assert_true(rack.can_swap())


func test_element_boost_lands_on_the_volley() -> void:
	var sim := LayerSim.new()
	var stack := LayerStack.new()
	stack.add_layer(&"spread")
	stack.add_layer(&"burn")
	sim.element_boost = WeaponRack.ELEMENT_BOOST
	assert_gt(sim.on_shot(Vector2(80, 360), stack, 4.0, 1.0), 0)
	assert_almost_eq(sim.first_element_scale(), WeaponRack.ELEMENT_BOOST, 0.001)
	sim.reset()
	sim.element_boost = 1.0
	sim.on_shot(Vector2(80, 360), stack, 4.0, 1.0)
	assert_almost_eq(sim.first_element_scale(), 1.0, 0.001)


func test_old_snapshot_loads_slot_a_and_empty_slot_b() -> void:
	var run := RunState.new(9)
	var registry := UpgradeRegistry.load_dir()
	run.add_upgrade(registry.get_def(&"extra_ship"))
	var snapshot := RunSnapshot.capture(run)
	snapshot.erase("weapon_slots")
	snapshot.erase("active_weapon_slot")
	var restored := RunSnapshot.restore(snapshot)
	assert_not_null(restored, str(RunSnapshot.last_errors))
	assert_eq(restored.rack.active, 0)
	assert_true(restored.rack.slots[0].upgrade_ids.has(&"extra_ship"))
	assert_eq(restored.rack.slots[1].upgrade_ids.size(), 0)
	assert_eq(restored.rules().i("extra_lives"), 1)


func test_new_snapshot_keeps_both_slots() -> void:
	var run := RunState.new(4)
	var registry := UpgradeRegistry.load_dir()
	run.add_upgrade(registry.get_def(&"rail_driver"))
	run.rack.slots[1].install(registry.get_def(&"glass_cannon"))
	run.rack.slots[1].summary = "Parked"
	var restored := RunSnapshot.restore(RunSnapshot.capture(run))
	assert_not_null(restored, str(RunSnapshot.last_errors))
	assert_true(restored.upgrade_ids.has(&"rail_driver"))
	assert_true(restored.rack.slots[1].upgrade_ids.has(&"glass_cannon"))
	assert_eq(restored.rack.slots[1].summary, "Parked")
	assert_eq(restored.rack.slots[0].upgrade_ids.size(), 1)


func test_rack_panel_clears_the_720_hud() -> void:
	assert_true(WeaponRackHud.fits(Vector2(1280, 720)))
	var panel := WeaponRackHud.panel_rect()
	var card := TutorialBanner.card_rect(Vector2(1280, 720))
	var ticker := TypingTicker.bar_rect(Vector2(1280, 720))
	var caption := CaptionLabel.plate_rect(Vector2(1280, 720), CaptionLabel.MAX_PLATE_WIDTH)
	assert_false(WeaveBarLayout.overlaps(panel, card))
	assert_false(WeaveBarLayout.overlaps(panel, ticker))
	assert_false(WeaveBarLayout.overlaps(panel, caption))
	assert_false(WeaveBarLayout.overlaps(panel, HudLayoutDef.new().power_bar_rect))
	var objectives := Rect2(24, 136, 300, 96)
	assert_false(WeaveBarLayout.overlaps(panel, objectives))
	var fx_button := Rect2(16, 662, 208, 38)
	assert_false(WeaveBarLayout.overlaps(panel, fx_button))
	var swap_keys: Array = InputSetup.KEY_BINDINGS["weapon_swap"]
	assert_false(swap_keys.has(KEY_F8))


func test_tutorial_teaches_the_swap() -> void:
	var ids := TutorialCatalog.step_ids()
	assert_true(ids.has("swap"))
	var body := ""
	for row in TutorialCatalog.steps():
		if String(row["id"]) == "swap":
			body = String(row["body"])
	assert_string_contains(body, "{weapon_swap}")
	var blob := ""
	for row in TutorialCatalog.how_to_sections(load("res://data/power_bar/classic.tres")):
		blob += String(row["title"]) + "\n" + String(row["body"]) + "\n"
	assert_string_contains(blob, "Swap")
	assert_string_contains(blob, "Tab")
	assert_string_contains(blob, "L3")


func test_swap_does_not_farm_extra_lives() -> void:
	var main := add_child_autofree(load("res://src/core/main.tscn").instantiate()) as Node
	var rc := main.get_node("RunController") as RunController
	rc.autoplay = true
	rc.world.set_physics_process(false)
	rc.start_run(3)
	var card := rc.registry.get_def(&"extra_ship")
	assert_not_null(card)
	rc.state = RunController.State.DRAFT
	rc._offer = [card]
	rc._draft_picker.target_slot = 1
	var before := rc.world.lives
	EventBus.upgrade_chosen.emit(card.id)
	assert_eq(rc.world.lives, before + 1)
	assert_eq(rc.run.rack.active, 0)
	assert_true(rc.run.rack.slots[1].upgrade_ids.has(&"extra_ship"))
	rc.state = RunController.State.PLAYING
	rc._on_weapon_swap_requested()
	assert_eq(rc.world.lives, before + 1)
	rc.run.rack.cooldown = 0.0
	rc._on_weapon_swap_requested()
	rc.run.rack.cooldown = 0.0
	rc._on_weapon_swap_requested()
	assert_eq(rc.world.lives, before + 1)
