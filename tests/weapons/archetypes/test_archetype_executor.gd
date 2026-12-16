extends GutTest
## WI-RUNTIME: one live executor, attributed effects and bounded persistence.


class RecordingSpace:
	extends ArchetypeSpace
	var incoming: Array[Dictionary] = []
	var spawned: Array[Dictionary] = []
	var damages: Array[Dictionary] = []
	var presented: Array[Dictionary] = []
	var erased: Array[int] = []
	var hp: Dictionary = {1: 1000.0, 2: 1000.0}

	func origin() -> Vector2:
		return Vector2.ZERO

	func source_id() -> int:
		return 77

	func targets() -> Array[Dictionary]:
		return [{"id": 1, "pos": Vector2(220, 0), "hp": hp[1]},
			{"id": 2, "pos": Vector2(220, 9), "hp": hp[2]}]

	func take_incoming() -> Array[Dictionary]:
		var out := incoming
		incoming = []
		return out

	func spawn_output(output: Dictionary, event: EffectEvent, cause_id: int) -> bool:
		spawned.append({"output": output.duplicate(true), "event": event, "cause_id": cause_id})
		return true

	func apply_damage(event: EffectEvent) -> Dictionary:
		var before := float(hp.get(event.target_id, 0.0))
		var effective := minf(before, event.damage)
		hp[event.target_id] = maxf(0.0, before - event.damage)
		var killed := before > 0.0 and float(hp[event.target_id]) <= 0.0
		damages.append(event.to_dict())
		return {"accepted": before > 0.0, "killed": killed, "contact": before > 0.0,
			"damage": effective, "overkill": maxf(0.0, event.damage - before),
			"target_id": event.target_id}

	func present(event: EffectEvent) -> void:
		presented.append(event.to_dict())

	func erase_output(cause_id: int, _reason: StringName) -> void:
		erased.append(cause_id)


func _fixture(id: StringName, evolution: StringName = &"") -> Dictionary:
	var rack := WeaponRack.new()
	var evolutions: Array[StringName] = []
	if evolution != &"":
		evolutions.append(evolution)
	assert_true(rack.slots[0].set_archetype(id, evolutions))
	var executor := ArchetypeExecutor.new()
	executor.bind_rack(rack, 19)
	var space := RecordingSpace.new()
	executor.bind_space(space)
	return {"rack": rack, "executor": executor, "space": space}


func _reflection(id: int, family: int = ProjectileClass.Kind.REFLECTABLE) -> Dictionary:
	return {"id": id, "pos": Vector2(40, 0), "vel": Vector2.LEFT * 40,
		"interaction": family, "radius": 6.0, "hostile": true, "perfect": true, "tick": 0}


func _capture(executor: ArchetypeExecutor, space: RecordingSpace, count: int = 1,
		slot: int = 0, first_id: int = 1) -> void:
	for index in count:
		var family := ProjectileClass.Kind.REFLECTABLE if index % 2 == 0 \
			else ProjectileClass.Kind.ABSORBABLE
		space.incoming.append(_reflection(first_id + index, family))
	executor.begin_tick(GameWorld.DT, slot)
	executor.end_tick()


func _deferred_event(tick: int) -> EffectEvent:
	var event := EffectEvent.new()
	event.source_id = 77
	event.archetype_id = &"solar_lance"
	event.effect_id = &"beam"
	event.target_id = 1
	event.damage = 4.0
	event.tick = tick
	return event


func test_catalog_has_twelve_live_definitions_with_executable_admission() -> void:
	assert_eq(ArchetypeLibrary.load_dir().size(), 12)
	assert_eq(ArchetypeAdmission.ids().size(), 12)
	assert_eq(ArchetypeLibrary.load_dir("res://data/archetypes_pending").size(), 0)


func test_outputs_drain_or_clear_according_to_existing_behaviour_contract() -> void:
	var fixture := _fixture(&"mirror_engine")
	_capture(fixture.executor, fixture.space)
	assert_true(fixture.executor.fire_main())
	var mirror: ArchetypeBehaviour = fixture.executor.behaviour_for(0)
	assert_eq(mirror.call("outputs").size(), 1)
	assert_eq(mirror.call("outputs").size(), 0, "Mirror outputs drain")
	var chrono := ChronoFractureBehaviour.new()
	chrono._outputs.append({"kind": &"echo_shot"})
	assert_eq(chrono.outputs().size(), 1)
	assert_eq(chrono.outputs().size(), 1, "Chrono outputs do not drain themselves")
	chrono.clear_outputs()
	assert_true(chrono.outputs().is_empty())
	fixture.executor.close(&"test")


func test_mirror_counter_event_spawns_without_applying_aggregate_damage() -> void:
	var fixture := _fixture(&"mirror_engine")
	_capture(fixture.executor, fixture.space)
	assert_true(fixture.executor.fire_main())
	fixture.executor.end_tick()
	assert_eq(fixture.space.spawned.size(), 1)
	assert_true(fixture.space.damages.is_empty(), "the aggregate volley is not a direct hit")
	var output: Dictionary = fixture.space.spawned[0]["output"]
	assert_eq(int(output["source_id"]), 77)
	assert_almost_eq(float(output["damage"]), 9.0, 0.0001, "perfect reflection boosts captured energy")
	assert_eq(fixture.executor.budget.secondary_count, 1)
	var cause_id := int(fixture.space.spawned[0]["cause_id"])
	fixture.executor.retire_cause(cause_id, &"expired")
	assert_eq(fixture.executor.budget.secondary_count, 0)
	var mirror := fixture.executor.behaviour_for(0) as MirrorEngineBehaviour
	fixture.executor.note_charge_stage(2)
	assert_false(fixture.executor.release_charge({"stage": 2}),
		"Mirror keeps its compatibility volley")
	assert_eq(int(mirror.counters()["charge_stage"]), 0)
	fixture.executor.close(&"test")


func test_solar_beam_event_and_spawn_request_damage_only_once() -> void:
	var fixture := _fixture(&"solar_lance")
	fixture.executor.begin_tick(GameWorld.DT, 0)
	assert_true(fixture.executor.release_charge({"stage": 3}))
	fixture.executor.end_tick()
	assert_eq(fixture.space.spawned.size(), 1)
	assert_true(fixture.space.damages.is_empty(), "spawn is not another hit")
	for tick in 6:
		fixture.executor.begin_tick(GameWorld.DT, 0)
		fixture.executor.end_tick()
	assert_eq(fixture.space.damages.size(), 1)
	assert_almost_eq(float(fixture.space.damages[0]["damage"]), 29.4, 0.0001)
	assert_eq(int(fixture.space.damages[0]["source_id"]), 77)
	assert_eq(fixture.space.spawned.size(), 1, "the view request did not spawn a second damage path")
	fixture.executor.close(&"test")


func test_deferred_events_and_secondary_release_are_deterministic() -> void:
	var fixture := _fixture(&"solar_lance")
	fixture.executor.budget = EffectBudget.new(3, 1, 64, 128)
	fixture.executor.begin_tick(GameWorld.DT, 0)
	for index in 2:
		var event := EffectEvent.new()
		event.source_id = 77
		event.archetype_id = &"solar_lance"
		event.effect_id = &"beam"
		event.target_id = index + 1
		event.damage = 4.0
		assert_eq(fixture.executor.budget.submit(event),
			EffectBudget.ACCEPTED if index == 0 else EffectBudget.DEFERRED)
	fixture.executor.end_tick()
	assert_eq(fixture.space.damages.size(), 1)
	assert_eq(int(fixture.space.damages[0]["target_id"]), 1)
	fixture.executor.begin_tick(GameWorld.DT, 0)
	fixture.executor.end_tick()
	assert_eq(fixture.space.damages.size(), 2)
	assert_eq(int(fixture.space.damages[1]["target_id"]), 2)
	assert_eq(fixture.executor.budget.pending_count(), 0)
	var mirror := _fixture(&"mirror_engine")
	_capture(mirror.executor, mirror.space, 2)
	mirror.executor.fire_main()
	mirror.executor.end_tick()
	assert_eq(mirror.executor.budget.secondary_count, 2)
	for row in mirror.space.spawned:
		mirror.executor.retire_cause(int(row["cause_id"]), &"test")
	assert_eq(mirror.executor.budget.secondary_count, 0)
	fixture.executor.close(&"test")
	mirror.executor.close(&"test")


func test_swap_parks_mirror_store_cancels_solar_and_keeps_one_clock() -> void:
	var fixture := _fixture(&"mirror_engine")
	assert_true(fixture.rack.slots[1].set_archetype(&"solar_lance"))
	fixture.executor.bind_rack(fixture.rack, 19)
	_capture(fixture.executor, fixture.space)
	var before: int = fixture.rack.mechanic_tick
	var mirror := fixture.executor.behaviour_for(0) as MirrorEngineBehaviour
	fixture.executor.park_active(&"swap")
	assert_eq(int(mirror.counters()["stored"]), 1)
	fixture.rack.active = 1
	fixture.executor.begin_tick(GameWorld.DT, 1)
	fixture.executor.release_charge({"stage": 3})
	fixture.executor.end_tick()
	assert_gt(fixture.rack.mechanic_tick, before)
	fixture.executor.park_active(&"swap")
	var solar := fixture.executor.behaviour_for(1) as SolarLanceBehaviour
	assert_eq(int(solar.counters()["active_beams"]), 0)
	assert_eq(int(solar.counters()["active_sunlines"]), 0)
	fixture.rack.active = 0
	assert_eq(int(mirror.counters()["stored"]), 1)
	assert_eq(fixture.rack.mechanic_tick, before + 1)
	fixture.executor.close(&"test")


func test_snapshot_defaults_and_round_trip_preserve_identity_evolution_and_budget() -> void:
	var old_run := RunState.new(4)
	var old_snapshot := RunSnapshot.capture(old_run)
	old_snapshot.erase("weapon_executor")
	var old_restored := RunSnapshot.restore(old_snapshot)
	assert_not_null(old_restored)
	assert_eq(old_restored.rack.slots[0].archetype_id, &"")
	assert_eq(old_restored.rack.mechanic_tick, 0)
	var fixture := _fixture(&"mirror_engine", MirrorEngineBehaviour.PARALLAX_CHOIR)
	_capture(fixture.executor, fixture.space, 2)
	var snapshot: Dictionary = fixture.rack.capture_executor()
	var parsed: Variant = JSON.parse_string(JSON.stringify(snapshot))
	var rack := WeaponRack.new()
	assert_true(rack.slots[0].set_archetype(&"mirror_engine", [MirrorEngineBehaviour.PARALLAX_CHOIR]))
	rack.restore_executor(parsed as Dictionary)
	var restored := ArchetypeExecutor.new()
	restored.bind_rack(rack, 19)
	var space := RecordingSpace.new()
	restored.bind_space(space)
	assert_eq(rack.slots[0].archetype_id, &"mirror_engine")
	assert_eq(rack.slots[0].evolution_ids, [MirrorEngineBehaviour.PARALLAX_CHOIR])
	assert_eq(rack.mechanic_tick, fixture.rack.mechanic_tick)
	assert_almost_eq(rack.mechanic_time, fixture.rack.mechanic_time, 0.0000001)
	assert_eq(int((restored.behaviour_for(0) as MirrorEngineBehaviour).counters()["stored"]), 2)
	restored.fire_main()
	restored.end_tick()
	assert_eq(space.spawned.size(), 4, "two counters and two family echoes restore exactly once")
	restored.end_tick()
	assert_eq(space.spawned.size(), 4, "a second drain cannot duplicate restored output")
	assert_eq(restored.budget.secondary_count, 4)
	restored.close(&"test")
	assert_eq(restored.budget.secondary_count, 0)
	fixture.executor.close(&"test")


func test_successive_run_snapshots_capture_the_latest_mechanic_state() -> void:
	var fixture := _fixture(&"mirror_engine")
	var run := RunState.new(91)
	run.rack = fixture.rack
	_capture(fixture.executor, fixture.space)
	var first := RunSnapshot.capture(run)
	var first_store: Array = first["weapon_slots"][0]["mechanic_state"]["store"]
	assert_eq(int(first_store[0]["id"]), 1)
	fixture.executor.fire_main()
	fixture.executor.end_tick()
	fixture.space.incoming.append(_reflection(2))
	fixture.executor.begin_tick(GameWorld.DT, 0)
	fixture.executor.end_tick()
	var second := RunSnapshot.capture(run)
	var second_store: Array = second["weapon_slots"][0]["mechanic_state"]["store"]
	assert_eq(int(second_store[0]["id"]), 2, "the second save is not the first save's store")
	var restored := RunSnapshot.restore(second)
	assert_not_null(restored, str(RunSnapshot.last_errors))
	var restored_store: Array = restored.rack.slots[0].mechanic_state["store"]
	assert_eq(int(restored_store[0]["id"]), 2)
	fixture.executor.close(&"test")


func test_snapshot_preserves_large_rng_state_exactly_through_json() -> void:
	const LARGE_STATE := 0x123456789ABCDEF0
	var fixture := _fixture(&"mirror_engine")
	fixture.executor._rngs[0].state = LARGE_STATE
	var expected := RandomNumberGenerator.new()
	expected.state = LARGE_STATE
	var snapshot: Dictionary = fixture.rack.capture_executor()
	assert_true(snapshot["rng_states"][0] is String)
	var parsed: Variant = JSON.parse_string(JSON.stringify(snapshot))
	var rack := WeaponRack.new()
	assert_true(rack.slots[0].set_archetype(&"mirror_engine"))
	rack.restore_executor(parsed as Dictionary)
	var restored := ArchetypeExecutor.new()
	restored.bind_rack(rack, 19)
	assert_eq(restored._rngs[0].state, LARGE_STATE)
	assert_eq(restored._rngs[0].randi(), expected.randi(), "the next draw also matches")
	restored.close(&"test")
	fixture.executor.close(&"test")


func test_classic_build_round_trip_preserves_modifier_picks_without_archetype() -> void:
	var build := WeaponBuild.new()
	var picks: Array[Dictionary] = [{"family": &"delivery", "id": &"spread", "priority": 2}]
	build.set_modifier_picks(picks)
	var restored := WeaponBuild.new()
	restored.from_dict(JSON.parse_string(JSON.stringify(build.to_dict())) as Dictionary,
		UpgradeRegistry.load_dir())
	assert_eq(restored.archetype_id, &"")
	assert_eq(restored.modifier_picks.size(), 1)
	assert_eq(StringName(restored.modifier_picks[0]["family"]), &"delivery")
	assert_eq(StringName(restored.modifier_picks[0]["id"]), &"spread")
	assert_eq(float(restored.modifier_picks[0]["priority"]), 2.0,
		"JSON represents numeric priorities as floats without losing their value")


func test_different_rack_replaces_transient_runtime_but_same_rack_preserves_it() -> void:
	var fixture := _fixture(&"mirror_engine")
	_capture(fixture.executor, fixture.space)
	var original: ArchetypeBehaviour = fixture.executor.behaviour_for(0)
	var replacement := WeaponRack.new()
	assert_true(replacement.slots[0].set_archetype(&"mirror_engine"))
	assert_eq(replacement.slots[0].identity_revision, fixture.rack.slots[0].identity_revision)
	fixture.executor.bind_rack(replacement, 19)
	assert_false(fixture.rack.executor_snapshot_handler.is_valid(),
		"the old rack cannot snapshot the new owner")
	var current: ArchetypeBehaviour = fixture.executor.behaviour_for(0)
	assert_ne(current, original)
	assert_eq(int((current as MirrorEngineBehaviour).counters()["stored"]), 0)
	assert_eq(replacement.mechanic_tick, 0)
	_capture(fixture.executor, fixture.space)
	var tick := replacement.mechanic_tick
	fixture.executor.bind_rack(replacement, 19)
	assert_eq(fixture.executor.behaviour_for(0), current)
	assert_eq(int((current as MirrorEngineBehaviour).counters()["stored"]), 1)
	assert_eq(replacement.mechanic_tick, tick)
	fixture.executor.close(&"test")


func test_replace_active_build_retires_only_old_owner_and_rebinds() -> void:
	var fixture := _fixture(&"mirror_engine")
	assert_true(fixture.rack.slots[1].set_archetype(&"mirror_engine"))
	fixture.executor.bind_rack(fixture.rack, 19)
	_capture(fixture.executor, fixture.space, 1, 0, 1)
	fixture.executor.fire_main()
	fixture.executor.end_tick()
	_capture(fixture.executor, fixture.space, 1, 1, 2)
	fixture.executor.fire_main()
	fixture.executor.end_tick()
	_capture(fixture.executor, fixture.space, 1, 1, 3)
	fixture.executor.begin_tick(GameWorld.DT, 0)
	var replaced_delay := _deferred_event(fixture.rack.mechanic_tick)
	var preserved_delay := _deferred_event(fixture.rack.mechanic_tick + 1)
	fixture.executor.budget.per_tick_events = 0
	assert_eq(fixture.executor.budget.submit(replaced_delay), EffectBudget.DEFERRED)
	fixture.executor._tick_slots[preserved_delay.tick] = 1
	assert_eq(fixture.executor.budget.submit(preserved_delay), EffectBudget.DEFERRED)
	var previous: WeaponBuild = fixture.rack.slots[0]
	var next := WeaponBuild.new()
	assert_true(next.set_archetype(&"mirror_engine"))
	assert_eq(next.archetype_id, previous.archetype_id)
	assert_eq(next.identity_revision, previous.identity_revision)
	var old_behaviour: ArchetypeBehaviour = fixture.executor.behaviour_for(0)
	var other_behaviour: ArchetypeBehaviour = fixture.executor.behaviour_for(1)
	var old_cause := int(fixture.space.spawned[0]["cause_id"])
	var other_cause := int(fixture.space.spawned[1]["cause_id"])
	var old_event := fixture.space.spawned[0]["event"] as EffectEvent
	var tick: int = fixture.rack.mechanic_tick
	var now: float = fixture.rack.mechanic_time
	var bound_space: ArchetypeSpace = fixture.executor.space
	fixture.rack.slots[0] = next
	var proxy := WeaponSystem.new()
	proxy.archetype_executor = fixture.executor
	proxy.replace_build(0, previous, next)
	proxy.free()
	assert_ne(fixture.executor.behaviour_for(0), old_behaviour)
	assert_eq(fixture.executor.behaviour_for(1), other_behaviour)
	assert_eq(int((other_behaviour as MirrorEngineBehaviour).counters()["stored"]), 1)
	assert_true(fixture.space.erased.has(old_cause))
	assert_false(fixture.space.erased.has(other_cause))
	assert_eq(fixture.executor.budget.pending_count(), 1)
	assert_eq(fixture.executor.budget.secondary_count, 1)
	assert_eq(fixture.rack.mechanic_tick, tick)
	assert_eq(fixture.rack.mechanic_time, now)
	assert_eq(fixture.executor.space, bound_space)
	fixture.executor._contact_dirty = false
	fixture.executor.note_accepted_contact(0, old_event,
		{"accepted": true, "killed": false, "damage": 1.0, "overkill": 0.0})
	assert_false(fixture.executor._contact_dirty, "a stale contact cannot proc the replacement")
	var current_event := EffectEvent.from_dict(old_event.to_dict())
	current_event.payload["owner"] = fixture.executor._owner_serials[0]
	fixture.executor.note_accepted_contact(0, current_event,
		{"accepted": true, "killed": false, "damage": 1.0, "overkill": 0.0})
	assert_true(fixture.executor._contact_dirty)
	var current_behaviour: ArchetypeBehaviour = fixture.executor.behaviour_for(0)
	var erased: int = fixture.space.erased.size()
	fixture.executor.replace_build(0, next, next)
	assert_eq(fixture.executor.behaviour_for(0), current_behaviour)
	assert_eq(fixture.space.erased.size(), erased, "same-object replacement is a no-op")
	fixture.executor.budget.per_tick_events = 1
	fixture.executor.begin_tick(GameWorld.DT, 1)
	fixture.executor.end_tick()
	assert_eq(fixture.space.damages.size(), 1, "only the other slot's deferred fact remains")
	assert_eq(fixture.executor.budget.pending_count(), 0)
	fixture.executor.close(&"test")


func test_replace_parked_build_preserves_active_owner_clock_and_space() -> void:
	var fixture := _fixture(&"mirror_engine")
	assert_true(fixture.rack.slots[1].set_archetype(&"mirror_engine"))
	fixture.executor.bind_rack(fixture.rack, 19)
	_capture(fixture.executor, fixture.space, 1, 0, 1)
	fixture.executor.fire_main()
	fixture.executor.end_tick()
	_capture(fixture.executor, fixture.space, 1, 1, 2)
	fixture.executor.fire_main()
	fixture.executor.end_tick()
	_capture(fixture.executor, fixture.space, 1, 0, 3)
	fixture.executor.begin_tick(GameWorld.DT, 0)
	var active_delay := _deferred_event(fixture.rack.mechanic_tick)
	var parked_delay := _deferred_event(fixture.rack.mechanic_tick + 1)
	fixture.executor.budget.per_tick_events = 0
	assert_eq(fixture.executor.budget.submit(active_delay), EffectBudget.DEFERRED)
	fixture.executor._tick_slots[parked_delay.tick] = 1
	assert_eq(fixture.executor.budget.submit(parked_delay), EffectBudget.DEFERRED)
	var previous: WeaponBuild = fixture.rack.slots[1]
	var next := WeaponBuild.new()
	assert_true(next.set_archetype(&"mirror_engine"))
	assert_eq(next.identity_revision, previous.identity_revision)
	var active_behaviour: ArchetypeBehaviour = fixture.executor.behaviour_for(0)
	var parked_behaviour: ArchetypeBehaviour = fixture.executor.behaviour_for(1)
	var active_cause := int(fixture.space.spawned[0]["cause_id"])
	var parked_cause := int(fixture.space.spawned[1]["cause_id"])
	var tick: int = fixture.rack.mechanic_tick
	var bound_space: ArchetypeSpace = fixture.executor.space
	fixture.rack.slots[1] = next
	fixture.executor.replace_build(1, previous, next)
	assert_eq(fixture.executor.behaviour_for(0), active_behaviour)
	assert_ne(fixture.executor.behaviour_for(1), parked_behaviour)
	assert_eq(int((active_behaviour as MirrorEngineBehaviour).counters()["stored"]), 1)
	assert_true(fixture.space.erased.has(parked_cause))
	assert_false(fixture.space.erased.has(active_cause))
	assert_eq(fixture.executor.budget.pending_count(), 1)
	assert_eq(fixture.executor.budget.secondary_count, 1)
	assert_eq(fixture.rack.mechanic_tick, tick)
	assert_eq(fixture.executor.space, bound_space)
	fixture.executor.budget.per_tick_events = 1
	fixture.executor.begin_tick(GameWorld.DT, 0)
	fixture.executor.end_tick()
	assert_eq(fixture.space.damages.size(), 1)
	assert_eq(fixture.executor.budget.pending_count(), 0)
	fixture.executor.close(&"test")
