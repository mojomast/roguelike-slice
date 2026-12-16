extends GutTest


func test_real_accepted_geometry_is_world_fixed_and_retired_by_owner() -> void:
	var demo := IdentityDemo.new()
	assert_true(demo.start(self, "singularity").is_empty())
	await get_tree().process_frame
	var space := demo.world.controller.weapons.horizontal_archetype
	var view := space._view
	var target := demo.lab.targets.live_targets()[0]
	var at := target.global_position
	var event := EffectEvent.new()
	event.archetype_id = &"singularity_driver"
	event.effect_id = &"compression"
	event.damage = 2.0
	event.tick = 8
	event.sequence = 1
	event.payload = {"pos": [600, 100], "aim": [0, 5], "length": 310.0,
		"width": 15.0, "cause_id": 77, "slot": 1, "owner": 9}
	var hp := target.health().hp
	space.apply_region_damage(event, &"ray")
	assert_lt(target.health().hp, hp)
	assert_eq(view.contacts.live.size(), 1)
	var row := view.contacts.live[0]
	assert_eq(row.pos, Vector2(600, 100))
	assert_eq(row.end, Vector2(600, 410))
	assert_eq(row.width, 15.0)
	assert_eq(row.hits[0], at)
	assert_eq(row.slot, 1)
	assert_eq(row.owner, 9)
	event.payload.clear()
	view.tick(GameWorld.DT, Vector2.ZERO, Vector2.LEFT)
	assert_eq(row.end, Vector2(600, 410))
	space.erase_output(78, &"expired")
	assert_eq(view.contacts.live.size(), 1)
	space.erase_output(77, &"expired")
	assert_true(view.contacts.live.is_empty())
	demo.close()


func test_refusals_never_mark_a_contact_and_visual_pressure_never_refuses_damage() -> void:
	var demo := IdentityDemo.new()
	assert_true(demo.start(self, "risk").is_empty())
	await get_tree().process_frame
	var space := demo.world.controller.weapons.horizontal_archetype
	var view := space._view
	var target := demo.lab.targets.live_targets()[0]
	var event := EffectEvent.new()
	event.archetype_id = &"storm_harvester"
	event.effect_id = &"lightning"
	event.damage = 1.0
	event.target_id = target.get_component(Hitbox).get_instance_id()
	event.payload = {"pos": [170, 360]}
	target.health().invulnerable_time = 1.0
	assert_false(space.apply_damage(event).accepted)
	assert_true(view.contacts.live.is_empty())
	target.health().invulnerable_time = 0.0
	for i in ArchetypeContactStrokes.CAPACITY + 2:
		event.sequence = i
		assert_true(space.apply_damage(event).accepted)
	assert_eq(view.contacts.live.size(), ArchetypeContactStrokes.CAPACITY)
	assert_eq(view.contacts.live[0].points[0], Vector2(170, 360))
	assert_eq(view.contacts.live[0].points[-1], target.global_position)
	assert_true(space.sync_construct(32, {"kind": &"prism", "pos": Vector2.ONE, "ttl": 1.0}))
	space.tick(0.5)
	assert_true(view.contacts.live.is_empty())
	assert_eq(view.records.size(), 1)
	space.apply_damage(event)
	assert_eq(view.contacts.live.size(), 1)
	space.reset_context()
	assert_true(view.contacts.live.is_empty())
	space.close(&"test")
	assert_true(view.records.is_empty())
	demo.close()


func test_flash_and_motion_preferences_independently_subdue_the_same_strokes() -> void:
	var settings := Settings.instance()
	var motion := settings.reduced_motion_enabled
	var options := AccessibilityOptions.live
	AccessibilityOptions.live = AccessibilityOptions.new()
	settings.reduced_motion_enabled = false
	AccessibilityOptions.live.flash_reduction = false
	assert_false(ArchetypeContactStrokes.quiet())
	AccessibilityOptions.live.flash_reduction = true
	assert_true(ArchetypeContactStrokes.quiet())
	AccessibilityOptions.live.flash_reduction = false
	settings.reduced_motion_enabled = true
	assert_true(ArchetypeContactStrokes.quiet())
	settings.reduced_motion_enabled = motion
	AccessibilityOptions.live = options


func test_live_lab_tapes_reach_each_distinct_contact_view() -> void:
	# Optional Compatibility evidence: render one frame per six unchanged
	# simulation steps at --fixed-fps 10. No GPU is required in ordinary CI.
	var destination := OS.get_environment("WI_VISUAL_CAPTURE_DIR")
	var capture := destination != "" and DisplayServer.get_name() != "headless"
	var recipes := {"singularity": [106, 170], "engineer": [111, 182, 204], "risk": [92]}
	var seen := {}
	for recipe: String in recipes:
		var demo := IdentityDemo.new()
		assert_true(demo.start(self, recipe).is_empty())
		await get_tree().process_frame
		var view := demo.world.controller.weapons.horizontal_archetype._view
		while demo.tick < int(recipes[recipe][-1]):
			demo.advance()
			if capture and demo.tick % 6 == 0:
				await get_tree().process_frame
			if demo.tick not in recipes[recipe]:
				continue
			for row in view.contacts.live:
				seen[row.kind] = int(seen.get(row.kind, 0)) + 1
				assert_gt(row.hits.size(), 0)
				if row.kind == &"shockwave":
					assert_gt(row.width, 0.0)
				if row.kind == &"split_ray":
					assert_ne(row.pos.y, row.end.y)
			for row in view.records:
				seen[row.kind] = int(seen.get(row.kind, 0)) + 1
			if capture:
				await RenderingServer.frame_post_draw
				var image := get_viewport().get_texture().get_image()
				assert_eq(image.save_png(destination.path_join("%s-%d.png" % [recipe, demo.tick])), OK)
		demo.close()
	for kind: StringName in [&"compression", &"well_spawn", &"lightning", &"shockwave",
			&"orbital_construct", &"prism"]:
		assert_has(seen, kind)
	assert_eq(seen.get(&"split_ray", 0), 2)
