extends GutTest
## Shared dispatch/ownership proof; content admission remains a separate gate.

var racks: Array[WeaponRack] = []


func after_each() -> void:
	for rack in racks:
		rack.executor_snapshot_handler = Callable()
	racks.clear()


class Space extends ArchetypeSpace:
	var applied: Array[EffectEvent] = []
	var spawned: Array[Dictionary] = []
	var erased: Array[int] = []
	var facts: Array[Dictionary] = []

	func spawn_output(output: Dictionary, _event: EffectEvent, _cause_id: int) -> bool:
		spawned.append(output)
		return true

	func apply_damage(event: EffectEvent) -> Dictionary:
		applied.append(event)
		return {"accepted": true, "damage": event.damage, "killed": false}

	func take_incoming() -> Array[Dictionary]:
		var out := facts
		facts = []
		return out

	func erase_output(cause: int, _reason: StringName) -> void:
		erased.append(cause)


func _executor(id: StringName, space: Space) -> ArchetypeExecutor:
	var executor := ArchetypeExecutor.new()
	# The caller must retain the rack; the executor deliberately owns it weakly.
	var rack := WeaponRack.new()
	assert_true(rack.slots[0].set_archetype(id))
	racks.append(rack)
	executor.bind_rack(rack, 5)
	executor.bind_space(space)
	executor.begin_tick(GameWorld.DT, 0)
	return executor


func test_catalog_declares_and_admits_all_twelve_with_explicit_routes() -> void:
	assert_eq(ArchetypeRuntimeCatalog.DEFINITIONS.size(), 12)
	for id: StringName in ArchetypeRuntimeCatalog.DEFINITIONS:
		var definition := ArchetypeLibrary.load_dir().get_def(id)
		if definition == null:
			definition = load("res://data/archetypes_pending/%s.tres" % id) as ArchetypeDef
		var behaviour := ArchetypeRuntimeCatalog.instantiate(definition)
		assert_not_null(behaviour, String(id))
		assert_true(ArchetypeRuntimeCatalog.admitted(id), String(id))
		assert_true(ArchetypeAdmission.permits(id), String(id))
		var events := ArchetypeRuntimeCatalog.spec(id)["events"] as Dictionary
		assert_false(events.is_empty(), String(id))
		for effect: StringName in events:
			assert_false(String(ArchetypeRuntimeCatalog.route(id, effect)["op"]).is_empty())
	assert_true(ArchetypeRuntimeCatalog.route(&"solar_lance", &"unregistered").is_empty())


func test_generic_direct_route_applies_once_and_unknown_route_refuses() -> void:
	var space := Space.new()
	var executor := _executor(&"solar_lance", space)
	var event := EffectEvent.new()
	event.archetype_id = &"solar_lance"
	event.effect_id = &"beam"
	event.target_id = 42
	event.damage = 7.0
	assert_eq(executor.budget.submit(event), EffectBudget.ACCEPTED)
	executor.end_tick()
	assert_eq(space.applied.size(), 1)
	executor.end_tick()
	assert_eq(space.applied.size(), 1)
	event = EffectEvent.from_dict(event.to_dict())
	event.effect_id = &"unknown"
	event.secondary_count = 1
	assert_eq(executor.budget.submit(event), EffectBudget.ACCEPTED)
	executor.end_tick()
	assert_eq(executor.route_refusals, 1)
	assert_eq(executor.budget.secondary_count, 0)
	assert_eq(space.applied.size(), 1)
	executor.close(&"test")


func test_effect_retirement_targets_original_space_after_perspective_bind() -> void:
	var side := Space.new()
	var executor := _executor(&"mirror_engine", side)
	side.facts = [{"id": 17, "pos": Vector2.ZERO, "vel": Vector2.LEFT,
		"interaction": ProjectileClass.Kind.REFLECTABLE, "perfect": false}]
	executor.begin_tick(GameWorld.DT, 0)
	executor.fire_main()
	executor.end_tick()
	assert_false(executor._causes.is_empty())
	var cause := int(executor._causes.keys()[0])
	var rail := Space.new()
	executor.bind_space(rail)
	executor.retire_cause(cause, &"expired")
	assert_eq(side.erased, [cause])
	assert_true(rail.erased.is_empty())
	executor.close(&"test")


func test_budget_flood_is_bounded_and_restore_keeps_only_64_deferred() -> void:
	var budget := EffectBudget.new(3, 0)
	budget.begin_tick(1)
	for i in 200:
		var event := EffectEvent.new()
		event.archetype_id = &"solar_lance"
		event.effect_id = &"beam"
		budget.submit(event)
	assert_eq(budget.pending_count(), EffectBudget.MAX_DEFERRED)
	assert_eq(budget.refused_count, 136)
	assert_lte(budget.history().size(), EffectBudget.HISTORY_SIZE)
	var restored := EffectBudget.new()
	restored.restore(budget.snapshot())
	assert_eq(restored.pending_count(), EffectBudget.MAX_DEFERRED)
	restored.begin_tick(2)
	assert_eq(restored.drain().size(), EffectBudget.PER_TICK_EVENTS)
	assert_eq(restored.pending_count(), 16)


func test_snapshot_cannot_grant_unowned_evolution_and_cancel_cannot_fire() -> void:
	var rack := WeaponRack.new()
	rack.slots[0].set_archetype(&"mirror_engine")
	rack.slots[0].mechanic_state = {"v": 1, "evolution": "parallax_choir"}
	var executor := ArchetypeExecutor.new()
	var space := Space.new()
	executor.bind_rack(rack, 5)
	executor.bind_space(space)
	assert_eq(executor.behaviour_for(0).snapshot()["evolution"], "")
	rack.slots[0].set_archetype(&"solar_lance")
	executor.begin_tick(GameWorld.DT, 0)
	executor.note_charge_stage(3)
	executor.cancel_charge(&"modal")
	executor.end_tick()
	assert_true(space.spawned.is_empty())
	assert_true(space.applied.is_empty())
	executor.close(&"test")


func test_sunline_presentation_stays_at_launch_when_hull_moves() -> void:
	var view := ArchetypeWeaponView.new()
	add_child_autofree(view)
	var launch := Vector2(100, 100)
	assert_true(view.spawn(1, {"kind": &"sunline", "pos": launch,
		"direction": Vector2.RIGHT, "length": 300.0, "width": 8.0, "ttl": 1.0}))
	view.tick(0.1, Vector2(200, 200), Vector2.DOWN)
	assert_eq(view.records[0]["pos"], launch)
	assert_eq(view.records[0]["aim"], Vector2.RIGHT)


func test_deferred_event_keeps_original_owner_after_tick_history_expires() -> void:
	var space := Space.new()
	var executor := _executor(&"solar_lance", space)
	var rack := executor.rack
	rack.slots[1].set_archetype(&"solar_lance")
	executor.budget.per_tick_events = 0
	var event := EffectEvent.new()
	event.archetype_id = &"solar_lance"
	event.effect_id = &"beam"
	event.target_id = 7
	event.damage = 2.0
	assert_eq(executor.budget.submit(event), EffectBudget.DEFERRED)
	assert_eq(event.payload["slot"], 0)
	rack.active = 1
	for tick in 140:
		executor.begin_tick(GameWorld.DT, 1)
		executor.end_tick()
	assert_false(executor._tick_slots.has(event.tick))
	executor.budget.per_tick_events = 48
	executor.begin_tick(GameWorld.DT, 1)
	executor.end_tick()
	assert_eq(space.applied.size(), 1)
	assert_eq(space.applied[0].payload["slot"], 0)
	var previous := rack.slots[0]
	rack.slots[0] = WeaponBuild.new()
	executor.replace_build(0, previous, rack.slots[0])
	executor._route_event(event)
	assert_eq(space.applied.size(), 1, "retired build ownership rejects a late contact")
	executor.close(&"test")
