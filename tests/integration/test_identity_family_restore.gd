extends GutTest

var main: Node
var rc: RunController
var previous: LevelDef


func before_each() -> void:
	previous = LevelLibrary.current()
	main = load("res://src/core/main.tscn").instantiate()
	add_child(main)
	rc = main.get_node("RunController") as RunController
	rc.profile.read_only = true
	rc.autoplay = false
	rc.tutorial_pending = false
	rc.world.set_physics_process(false)
	rc.start_run(40)
	rc.weapon_access.panel.request_keep()


func after_each() -> void:
	rc.return_to_title()
	main.free()
	get_tree().paused = false
	LevelLibrary.activate(previous)
	WeaveMods.clear_all()


func _live() -> Dictionary:
	var weapons := rc.world.controller.weapons
	return weapons.weave_view.resolved_plan(weapons.weave)


func _check(build: WeaponBuild, live: Dictionary) -> void:
	var actual := BuildFamilySelection.plan(build)
	for field in ["presentation_signature", "stack_counts", "element_copy_counts", "trigger_copy_counts",
			"delivery", "movement", "elements", "triggers", "transformation"]:
		assert_eq(actual[field], live[field], build.label + " " + field)


func _json_run() -> RunState:
	var snapshot := RunSnapshot.capture(rc.run)
	return RunSnapshot.restore(RunSnapshot.from_json(RunSnapshot.to_json(snapshot)))


func test_seed_40_b_retains_bar_trigger_without_claiming_catalog_equipment() -> void:
	var b := rc.run.rack.slots[1]
	assert_true(b.equip(WeaponOfferCatalog.load_live().get_entry(&"rear_guard")))
	assert_true(b.install(rc.registry.get_def(&"archetype_graviton_well")))
	assert_true(b.install(rc.registry.get_def(&"archetype_graviton_well_perihelion_engine")))
	rc._on_weapon_swap_requested()
	var bar := rc.world.controller.receiver.bar
	bar.cursor = bar.layout.index_of(&"missile")
	assert_eq(bar.activate(), &"missile")
	rc.world.step(GameWorld.DT)
	var live := _live()
	assert_has(live.triggers, &"explode")
	assert_has(BuildFamilySelection.families(b), &"trigger")
	var saved := _json_run()
	assert_eq(saved.rack.active, 1)
	assert_eq(saved.rack.current().secondary_id, &"")
	assert_eq(saved.rack.current().evolution_ids, [&"perihelion_engine"])
	assert_eq(BuildFamilySelection.families(saved.rack.current()), BuildFamilySelection.families(b))
	_check(saved.rack.current(), live)
	rc.return_to_title()
	rc.resume_state = saved
	rc.start_run()
	_check(rc.run.rack.current(), live)
	rc.world.step(GameWorld.DT)
	assert_eq(_live().stack_counts, live.stack_counts)
	assert_eq(_live().triggers, live.triggers)


func test_parked_primary_and_fusion_survive_other_slot_power_loss_and_json() -> void:
	var controller := rc.world.controller
	var bar := controller.receiver.bar
	var a := rc.run.rack.current()
	var b := rc.run.rack.slots[1]
	var untouched := b.to_dict()
	rc.world.step(GameWorld.DT)
	for slot in bar.layout.slots:
		if slot.exclusive_group == &"main":
			bar.cursor = bar.layout.index_of(slot.id)
			assert_eq(controller.receiver.activate(Vector2.ZERO), slot.id)
			break
	controller.weapons.infuse(&"blast")
	rc.world.step(GameWorld.DT)
	var live := _live()
	assert_ne(controller.weapons.fusion.primary, &"shot")
	assert_has(a.absorbed, &"shot")
	assert_has(a.infused, &"blast")
	assert_eq(b.to_dict(), untouched)
	var active := _json_run()
	_check(active.rack.current(), live)
	rc._on_weapon_swap_requested()
	var parked := a.to_dict()
	controller.weapons.on_power_lost(bar.rules)
	bar.lose_power()
	controller.receiver.announce()
	rc.world.step(GameWorld.DT)
	var saved := _json_run()
	assert_eq(saved.rack.active, 1)
	assert_eq(a.to_dict(), parked)
	_check(saved.rack.slots[0], live)
	_check(saved.rack.current(), _live())
	assert_true(saved.rack.current().infused.is_empty())
	assert_eq(saved.rack.current().bar_main_level, 0)
	rc.return_to_title()
	rc.resume_state = active
	rc.start_run()
	rc.world.step(GameWorld.DT)
	assert_eq(_live().presentation_signature, live.presentation_signature)
	assert_eq(rc.world.controller.weapons.fusion.infused, [&"blast"])


func test_card_mod_order_caps_and_new_capsules_supersede_the_cached_plan() -> void:
	var build := rc.run.rack.current()
	assert_true(build.install(rc.registry.get_def(&"arc_coil")))
	EventBus.upgrades_changed.emit(build.upgrades.duplicate())
	WeaveMods.slot(&"burn_chip")
	WeaveMods.slot(&"poison_vial")
	WeaveMods.slot(&"freeze_vent")
	rc.world.step(GameWorld.DT)
	var before := _live()
	assert_false(before.stack_counts.has(&"shock"), "fourth element evicts the earlier card mod")
	_check(_json_run().rack.current(), before)
	for i in WeaveMods.CAPSULES_PER_LAYER:
		EventBus.pickup_collected.emit(&"capsule", Vector2.ZERO)
	var fresh := BuildFamilySelection.plan(build)
	assert_ne(fresh.presentation_signature, before.presentation_signature)
	_check(_json_run().rack.current(), fresh)
	rc.world.step(GameWorld.DT)
	assert_eq(_live().presentation_signature, fresh.presentation_signature)


func test_old_rows_default_to_unpowered_even_when_the_live_bar_has_a_missile() -> void:
	var bar := rc.world.controller.receiver.bar
	bar.cursor = bar.layout.index_of(&"missile")
	assert_eq(rc.world.controller.receiver.activate(Vector2.ZERO), &"missile")
	var snapshot := RunSnapshot.capture(rc.run)
	for row: Dictionary in snapshot.weapon_slots:
		for key in ["bar_main_rule", "bar_main_level", "bar_missile_level"]:
			row.erase(key)
	var restored := RunSnapshot.restore(snapshot)
	assert_not_null(restored)
	for build in restored.rack.slots:
		assert_eq(build.bar_main_rule, "shot_weapon")
		assert_eq(build.bar_missile_level, 0)
		assert_eq(build.secondary_id, &"")
	assert_eq(bar.level(&"missile"), 1)
	assert_eq(rc.run.rack.current().bar_missile_level, 1)
