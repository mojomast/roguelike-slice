extends GutTest
## Production ids, offer continuations and equipment authority in actual main.

var main: Node
var rc: RunController
var previous_level: LevelDef


func before_each() -> void:
	previous_level = LevelLibrary.current()
	main = load("res://src/core/main.tscn").instantiate()
	add_child(main)
	rc = main.get_node("RunController") as RunController
	rc.profile.read_only = true
	rc.autoplay = false
	rc.tutorial_pending = false
	rc.world.set_physics_process(false)


func after_each() -> void:
	for action in ["charge", "weapon_swap", "move_right"]:
		Input.action_release(action)
	rc.return_to_title()
	main.free()
	get_tree().paused = false
	LevelLibrary.activate(previous_level)
	WeaveMods.clear_all()


func _start() -> WeaponOfferPanel:
	rc.start_run(37)
	assert_true(rc.weapon_access.active())
	assert_false(rc.world.running)
	assert_eq(rc.world.tick_count, 0)
	return rc.weapon_access.panel


func _step(ticks: int) -> void:
	for tick in ticks:
		rc.world.step(GameWorld.DT)


func test_opening_has_three_distinct_choices_and_keep_resumes_once() -> void:
	var panel := _start()
	var ids: Array[StringName] = []
	for entry in panel.current_offer():
		assert_false(ids.has(entry.weapon_id))
		ids.append(entry.weapon_id)
	assert_eq(ids.size(), 3)
	assert_true(panel.request_keep())
	assert_false(panel.request_keep())
	assert_false(rc.weapon_access.active())
	assert_true(rc.world.running)
	assert_true(rc.run.weapon_opening_done)
	assert_eq(rc.run.rack.current().primary_id, &"")
	rc.start_run(37)
	var repeated: Array[StringName] = []
	for entry in rc.weapon_access.panel.current_offer():
		repeated.append(entry.weapon_id)
	assert_eq(repeated, ids)


func test_active_and_parked_equip_use_real_catalog_ids_and_real_swap() -> void:
	var panel := _start()
	var selected := panel.selected_entry().weapon_id
	panel.set_slot(1)
	panel.equip_selected()
	assert_eq(rc.run.rack.slots[1].primary_id, selected)
	assert_eq(rc.run.rack.slots[0].primary_id, &"")
	Input.action_press("weapon_swap")
	_step(1)
	Input.action_release("weapon_swap")
	assert_eq(rc.run.rack.active, 1)
	var weapons := rc.world.controller.weapons
	assert_eq(weapons.main_weapon(rc.world.controller.receiver.bar).id, selected)
	assert_true(rc.weapon_access.equip(&"rail", 1))
	assert_eq(weapons.main_weapon(rc.world.controller.receiver.bar).id, &"rail")


func test_recurring_offer_resumes_original_draft_and_preserves_draft_rng() -> void:
	_start().request_keep()
	var expected := RunState.new(37)
	expected.variety_seed = 37
	var expected_ids: Array[StringName] = []
	for card in expected.roll_draft(rc.registry):
		expected_ids.append(card.id)
	rc._on_sector_finished(true)
	assert_true(rc.weapon_access.active())
	assert_eq(rc.weapon_access.panel.current_offer().size(), 1)
	rc.weapon_access.panel.request_keep()
	assert_eq(rc.state, RunController.State.DRAFT)
	var actual_ids: Array[StringName] = []
	for card in rc._offer:
		actual_ids.append(card.id)
	assert_eq(actual_ids, expected_ids)
	assert_true(actual_ids.has(&"archetype_mirror_engine"))
	assert_eq(rc.run.weapon_offer_sector, 0)
	assert_false(rc.weapon_access.panel.request_keep())
	assert_eq(rc._offer.size(), 3)


func test_all_catalog_ids_resolve_immediately_and_round_trip_json() -> void:
	_start().request_keep()
	var weapons := rc.world.controller.weapons
	var bar := rc.world.controller.receiver.bar
	assert_eq(rc.weapon_access.catalog.size(), 28)
	for entry in rc.weapon_access.catalog.entries():
		assert_true(rc.weapon_access.equip(entry.weapon_id, 0))
		var actual := weapons.missile_weapon(bar) if entry.is_secondary() else weapons.main_weapon(bar)
		assert_same(actual, entry.weapon)
		assert_true(WeaponSystem._deals_damage(actual))
	assert_true(rc.weapon_access.equip(&"rail", 0))
	assert_true(rc.weapon_access.equip(&"arc", 1))
	assert_true(rc.weapon_access.equip(&"missile", 1))
	var restored := RunSnapshot.restore(JSON.parse_string(JSON.stringify(RunSnapshot.capture(rc.run))) as Dictionary)
	assert_not_null(restored)
	assert_eq(restored.rack.slots[0].primary_id, &"rail")
	assert_eq(restored.rack.slots[1].primary_id, &"arc")
	assert_eq(restored.rack.slots[1].secondary_id, &"missile")
	rc.resume_state = restored
	rc.start_run(37)
	assert_false(rc.weapon_access.active())
	assert_eq(rc.world.controller.weapons.main_weapon(rc.world.controller.receiver.bar).id, &"rail")


func test_main_purchase_replaces_only_active_primary_and_other_purchases_keep_missile() -> void:
	_start().request_keep()
	var receiver := rc.world.controller.receiver
	var weapons := rc.world.controller.weapons
	assert_true(rc.weapon_access.equip(&"rail", 0))
	assert_true(rc.weapon_access.equip(&"arc", 1))
	assert_true(rc.weapon_access.equip(&"mine_layer", 0))
	for index in receiver.bar.layout.slots.size():
		if receiver.bar.layout.slots[index].id == &"speed":
			receiver.bar.cursor = index
			receiver.activate(Vector2.ZERO)
	assert_eq(weapons.main_weapon(receiver.bar).id, &"rail")
	assert_eq(weapons.missile_weapon(receiver.bar).id, &"mine_layer")
	for index in receiver.bar.layout.slots.size():
		if receiver.bar.layout.slots[index].id == &"double":
			receiver.bar.cursor = index
			receiver.activate(Vector2.ZERO)
	assert_eq(rc.run.rack.current().primary_id, &"")
	assert_eq(rc.run.rack.slots[1].primary_id, &"arc")
	assert_eq(weapons.main_weapon(receiver.bar).id, &"double")
	assert_eq(weapons.missile_weapon(receiver.bar).id, &"mine_layer")


func test_unknown_or_wrong_role_optional_ids_fall_back_safely() -> void:
	var build := WeaponBuild.new()
	build.from_dict({"primary_id": "missile", "secondary_id": "rail"}, rc.registry)
	assert_eq(build.primary_id, &"")
	assert_eq(build.secondary_id, &"")
	build.from_dict({"primary_id": "missing", "secondary_id": 42}, rc.registry)
	assert_eq(build.primary_id, &"")
	assert_eq(build.secondary_id, &"")


func test_equipment_survives_real_tunnel_return_and_sector_restart() -> void:
	_start().request_keep()
	rc.weapon_access.equip(&"rail", 0)
	rc.weapon_access.equip(&"mine_layer", 0)
	rc.world.controller.shield_hp = 20
	rc.world.director.time = rc.world.tunnel.enter_at
	_step(1)
	var mode := rc.world.tunnel.mode
	assert_not_null(mode)
	if mode == null:
		return
	assert_eq(mode.weapons.main.id, &"rail")
	assert_eq(mode.weapons.missile.id, &"mine_layer")
	mode.duration = mode.elapsed + GameWorld.DT
	for tick in 120:
		if rc.world.tunnel.mode == null:
			break
		_step(1)
	assert_null(rc.world.tunnel.mode)
	var weapons := rc.world.controller.weapons
	var bar := rc.world.controller.receiver.bar
	assert_eq(weapons.main_weapon(bar).id, &"rail")
	assert_eq(weapons.missile_weapon(bar).id, &"mine_layer")
	rc._begin_sector()
	assert_eq(weapons.main_weapon(bar).id, &"rail")
	assert_eq(weapons.missile_weapon(bar).id, &"mine_layer")


func test_offer_close_gates_held_actions_until_release() -> void:
	var panel := _start()
	Input.action_press("charge")
	Input.action_press("weapon_swap")
	Input.action_press("move_right")
	panel.request_keep()
	var at := rc.world.player.position
	_step(2)
	assert_eq(rc.world.player.position, at)
	assert_eq(rc.run.rack.active, 0)
	assert_false(rc.world.controller.weapons.charge_wiring.model.is_charging())
	Input.action_release("charge")
	Input.action_release("weapon_swap")
	Input.action_release("move_right")
	_step(1)
	Input.action_press("weapon_swap")
	_step(1)
	assert_eq(rc.run.rack.active, 1)
