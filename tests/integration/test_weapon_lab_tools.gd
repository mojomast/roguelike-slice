extends GutTest

var main: Node
var rc: RunController
var previous_level: LevelDef
var previous_provider: Callable


func before_each() -> void:
	previous_level = LevelLibrary.current()
	previous_provider = WeaponLabConfig._archetype_provider
	main = load("res://src/core/main.tscn").instantiate()
	add_child(main)
	rc = main.get_node("RunController") as RunController
	rc.profile.read_only = true
	rc.tutorial_pending = false
	rc.autoplay = false
	rc.world.set_physics_process(false)
	rc.start_weapon_lab()


func after_each() -> void:
	Input.action_release("fire")
	rc.return_to_title()
	main.free()
	get_tree().paused = false
	await get_tree().process_frame
	WeaponLabConfig.set_archetype_provider(previous_provider)
	LevelLibrary.activate(previous_level)
	WeaveMods.clear_all()


func test_randomized_parked_build_applies_without_replacing_active_gun() -> void:
	var lab := rc.weapon_lab
	var active := rc.run.rack.current()
	var original := lab.config.builds[1].to_dict()
	lab.panel.select_edit_slot(1)
	lab.panel.randomize_draft()
	var chosen := lab.panel.current_draft().to_dict()
	assert_ne(chosen, original)
	assert_eq(lab.config.builds[1].to_dict(), original, "roll is still a pending edit")
	assert_eq(rc.run.rack.current(), active)
	lab.panel.apply()
	assert_eq(lab.config.builds[1].to_dict(), chosen)
	assert_eq(rc.run.rack.current(), active)
	assert_eq(rc.run.rack.active, 0)
	assert_false(lab.editor_open())
	assert_true(rc.training_session)


func test_editor_spawns_real_enemies_and_production_fire_displays_damage_then_cleans_up() -> void:
	var lab := rc.weapon_lab
	var controls := lab.panel.range_controls
	assert_true(controls.select_enemy(&"dart"))
	controls.button("spawn").pressed.emit()
	assert_eq(lab.scenario, WeaponLabTargets.SCENARIO_EMPTY)
	assert_eq(lab.targets.live_count(), 0)
	assert_eq(lab.spawner.live_count(), 1)
	assert_eq(rc.world.ctx.enemies.size(), 1)
	var enemy := rc.world.ctx.enemies[0] as Entity
	assert_eq(enemy.entity_id, &"dart")
	assert_eq(enemy.health().max_hp, enemy.def.hp, "normal authored HP")
	assert_true(lab.editor_open())
	assert_false(rc.world.running)
	var numbers := lab.damage_numbers
	lab.close_editor()
	Input.action_press("fire")
	var hit := false
	for tick in 180:
		rc.world.step(GameWorld.DT)
		if numbers.live_count() > 0:
			hit = true
			break
	assert_true(hit, "production rail fire creates visible damage records")
	assert_gt(rc.world.controller.weapons.hits_landed, 0)
	lab.open_editor()
	controls.button("damage").pressed.emit()
	assert_false(lab.show_damage)
	assert_eq(numbers.live_count(), 0)
	controls.button("clear").pressed.emit()
	assert_eq(lab.spawner.live_count(), 0)
	assert_true(rc.world.ctx.enemies.is_empty())
	assert_eq(rc.world.bullets.count(BulletField.Team.ENEMY), 0)
	assert_true(lab.editor_open())
	rc.return_to_title()
	assert_null(rc.weapon_lab)
	assert_false(rc.training_session)


func test_spawn_limits_reset_and_scenario_switch_keep_both_builds() -> void:
	var lab := rc.weapon_lab
	var before_a := lab.config.builds[0].to_dict()
	var before_b := lab.config.builds[1].to_dict()
	assert_eq(lab.spawn_enemies(&"not_a_live_enemy", 3, true), 0)
	assert_eq(lab.targets.live_count(), 1, "invalid requests do not clear the current range")
	for batch in 8:
		lab.spawn_enemies(&"dart", 5, true)
	assert_lte(lab.spawner.live_count(), WeaponLabSpawner.MAX_ENEMIES)
	lab.reset_arena()
	assert_eq(lab.spawner.live_count(), 0)
	assert_true(rc.world.ctx.enemies.is_empty())
	lab.spawn_enemies(&"dart", 3, true)
	lab.set_scenario(WeaponLabTargets.SCENARIO_REFLECT)
	assert_eq(lab.spawner.live_count(), 0)
	assert_eq(lab.targets.live_count(), 1)
	assert_eq(lab.config.builds[0].to_dict(), before_a)
	assert_eq(lab.config.builds[1].to_dict(), before_b)
