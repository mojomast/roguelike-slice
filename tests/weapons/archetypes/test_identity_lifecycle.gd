extends GutTest
## Pre-admission fixtures substitute only catalog installation. All hooks,
## serialization, budget admission, dispatch and retirement are production.

var rack: WeaponRack
var executor: ArchetypeExecutor
var space: RecordingSpace
var cues: Array[Dictionary] = []


class RecordingSpace extends ArchetypeSpace:
	var hits: Array[EffectEvent] = []
	var launches: Array[Dictionary] = []
	var reflections: Array[Dictionary] = []
	var rows: Array[Dictionary] = []
	var position := Vector2.ZERO
	var previous := Vector2.ZERO

	func origin() -> Vector2:
		return position

	func context_facts() -> Dictionary:
		var old := previous
		previous = position
		return {"previous_position": old}

	func targets() -> Array[Dictionary]:
		return [{"id": 1, "pos": Vector2(60, 0), "hp": 100.0},
			{"id": 2, "pos": Vector2(90, 0), "hp": 100.0}]

	func take_graze_facts() -> Array[Dictionary]:
		var facts := rows
		rows = []
		return facts

	func take_incoming() -> Array[Dictionary]:
		var facts := reflections
		reflections = []
		return facts

	func apply_damage(event: EffectEvent) -> Dictionary:
		hits.append(event)
		return {"accepted": true, "damage": event.damage, "killed": false}

	func spawn_output(output: Dictionary, _event: EffectEvent, _cause: int) -> bool:
		launches.append(output)
		return true

	func sync_construct(_cause: int, _descriptor: Dictionary) -> bool:
		return true


func before_each() -> void:
	cues.clear()
	EventBus.weapon_audio_requested.connect(_heard)


func after_each() -> void:
	executor.close(&"test")
	EventBus.weapon_audio_requested.disconnect(_heard)


func _heard(fact: Dictionary) -> void:
	cues.append(fact)


func _install(id: StringName, evolutions: Array[StringName] = []) -> void:
	rack = WeaponRack.new()
	rack.current().archetype_id = id
	rack.current().evolution_ids = evolutions
	executor = ArchetypeExecutor.new()
	executor.bind_rack(rack, 19)
	space = RecordingSpace.new()
	executor.bind_space(space)
	if executor.behaviour_for(0) == null:
		var definition := ArchetypeLibrary.load_dir().get_def(id)
		if definition == null:
			definition = load("res://data/archetypes_pending/%s.tres" % id) as ArchetypeDef
		var instance := ArchetypeRuntimeCatalog.instantiate(definition)
		ArchetypeRuntimeCatalog.configure_evolutions(instance, definition, evolutions)
		executor._behaviours[0] = instance


func _advance(count: int, slot: int = 0) -> void:
	rack.active = slot
	for i in count:
		executor.begin_tick(GameWorld.DT, slot)
		executor.end_tick()


func _hit(id: int) -> void:
	var hit := EffectEvent.new()
	hit.target_id = id
	hit.archetype_id = &"weapon"
	hit.effect_id = &"arc"
	hit.damage_kind = &"electric"
	hit.payload["position"] = Vector2(60, 0)
	executor.note_accepted_contact(0, hit, {"accepted": true, "damage": 10.0})


func _save() -> Dictionary:
	return JSON.parse_string(JSON.stringify(rack.capture_executor())) as Dictionary


func test_every_identity_parks_restores_and_crosses_a_space_boundary_without_rearming() -> void:
	for id: StringName in ArchetypeRuntimeCatalog.DEFINITIONS:
		_install(id)
		_advance(1)
		executor.note_charge_stage(2)
		executor.park_active(&"swap")
		_advance(50, 1)
		var saved := _save()
		var before := cues.size()
		executor.restore(saved)
		assert_eq(cues.size(), before, String(id))
		assert_eq(executor._charge_stages, [0, 0], String(id))
		assert_eq(executor.budget.secondary_count, 0, String(id))
		assert_eq(executor._ages[0], 1, String(id))
		var rail := RecordingSpace.new()
		executor.bind_space(rail)
		_advance(1)
		assert_true(rail.hits.is_empty() and rail.launches.is_empty(), String(id))
		executor.park_active(&"death")
		executor.close(&"test")
		assert_eq(executor._causes.size(), 0, String(id))
		assert_eq(executor.budget.secondary_count, 0, String(id))


func test_parked_record_clocks_and_contact_lifetimes_do_not_age_with_the_other_slot() -> void:
	for id: StringName in [&"thunder_cathedral", &"blood_bloom", &"orbital_foundry",
			&"phase_guillotine", &"storm_harvester", &"prismatic_choir", &"void_anchors"]:
		_install(id)
		space.position = Vector2(20, 0)
		space.rows = [{"id": 2, "pos": Vector2(30, 0), "gap": 2.0}]
		_advance(1)
		if id in [&"prismatic_choir", &"void_anchors"]:
			executor.release_charge({"stage": 1})
		if id in [&"blood_bloom", &"orbital_foundry", &"thunder_cathedral"]:
			for i in 3:
				_hit(1)
		executor.end_tick()
		var records: Array = executor.behaviour_for(0).snapshot().records
		assert_eq(records.size(), 1, String(id))
		executor.park_active(&"swap")
		_advance(321, 1)
		executor.restore(_save())
		_advance(1)
		assert_eq(executor.behaviour_for(0).snapshot().records.size(), 1, String(id))
		assert_eq(executor._ages[0], 2)
		executor.park_active(&"swap")
		_advance(1, 1)
		executor.bind_space(RecordingSpace.new())
		var state := executor.behaviour_for(0).snapshot()
		assert_eq(state.records.size(), 1 if id == &"orbital_foundry" else 0, String(id))
		if id == &"storm_harvester":
			assert_eq(state.meter, 1, "earned charge survives, old shot serials do not")
		executor.close(&"test")


func test_chrono_resume_preserves_unplayed_delay_and_does_not_clone_spent_echo() -> void:
	_install(&"chrono_fracture")
	_advance(1)
	executor.set_fire_damage(8.0)
	executor.fire_main()
	executor.park_active(&"swap")
	_advance(160, 1)
	executor.restore(_save())
	_advance(23)
	assert_eq(space.launches.size(), 0)
	_advance(1)
	assert_eq(space.launches.size(), 1)
	assert_eq(space.launches[0].damage, 4.0)
	assert_eq(executor.budget.secondary_count, 1)
	executor.restore(_save())
	assert_eq(executor.budget.secondary_count, 0)
	_advance(40)
	assert_eq(space.launches.size(), 1)


func test_restore_discards_unrouted_outputs_and_reconciles_only_durable_reservations() -> void:
	_install(&"mirror_engine")
	space.reflections = [{"id": 5, "interaction": ProjectileClass.Kind.REFLECTABLE, "perfect": true}]
	_advance(1)
	executor.fire_main()
	var saved := _save()
	saved.states[0]["outputs"] = executor.behaviour_for(0).snapshot().outputs
	saved.budget = executor.budget.snapshot()
	executor.restore(saved)
	executor.end_tick()
	assert_true(space.launches.is_empty())
	assert_eq(executor.budget.secondary_count, 0)
	executor.close(&"test")
	_install(&"solar_lance", [&"heliocentric_oath"])
	_advance(1)
	executor.release_charge({"stage": 3})
	_advance(1)
	assert_eq(executor.budget.secondary_count, 1)
	executor.restore(_save())
	assert_eq(executor.budget.secondary_count, 1)
	executor.park_active(&"swap")
	assert_eq(executor.budget.secondary_count, 0)


func test_restored_field_retains_ttl_and_discards_stale_orbit_handles() -> void:
	_install(&"graviton_well")
	_advance(1)
	executor.fire_main()
	executor.end_tick()
	_advance(12)
	var saved := _save()
	saved.states[0].orbits = [{"projectile_id": 999}]
	saved.states[0].reserved_secondaries = 46
	executor.restore(saved)
	assert_eq(executor.budget.secondary_count, 1)
	assert_eq(executor.behaviour_for(0).snapshot().orbits.size(), 0)
	_advance(59)
	assert_eq(space.hits.size(), 0)
	_advance(1)
	assert_eq(space.hits.size(), 2)
	assert_eq(executor.budget.secondary_count, 0)
	_advance(30)
	assert_eq(space.hits.size(), 2)


func test_cues_follow_accepted_facts_and_cancel_is_not_a_release() -> void:
	_install(&"mirror_engine")
	executor.set_audio_metadata(0, {"signature": "build-A", "element_ids": [&"arc"]})
	space.reflections = [{"id": 17, "interaction": ProjectileClass.Kind.REFLECTABLE, "perfect": true}]
	_advance(1)
	executor.note_charge_started()
	executor.note_charge_stage(2)
	executor.note_charge_stage(2)
	executor.cancel_charge(&"modal")
	executor.fire_main()
	executor.end_tick()
	_hit(1)
	_hit(2)
	var phases: Array[StringName] = []
	for cue in cues:
		assert_eq(cue.signature, "build-A")
		assert_eq(cue.archetype_id, &"mirror_engine")
		phases.append(cue.phase)
	assert_eq(phases, [&"build", &"reflect", &"charge_start", &"charge_sustain",
		&"charge_threshold", &"cancel", &"attack", &"impact"])
