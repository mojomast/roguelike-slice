extends GutTest
## EVO-WPN-MIRROR: deterministic capture, evolution, bounds and persistence.

const EPSILON := 0.0001
const SOURCE_ID := 77


func _definition() -> ArchetypeDef:
	var library := ArchetypeLibrary.load_dir()
	var errors := library.validation_errors()
	assert_eq(errors.size(), 0, "\n".join(errors))
	var definition := library.get_def(&"mirror_engine")
	assert_not_null(definition)
	assert_eq(definition.charge_affinity, ArchetypeDef.Affinity.USES)
	assert_eq(definition.reflect_affinity, ArchetypeDef.Affinity.TRANSFORMS)
	return definition


func _projectile(id: int, interaction: int) -> Dictionary:
	return {"id": id, "pos": Vector2(500.0 + id, 180.0),
		"vel": Vector2(-120.0, 0.0), "interaction": interaction}


func _ctx(budget: EffectBudget, tick: int, incoming: Array[Dictionary],
		rng: RandomNumberGenerator) -> Dictionary:
	return {
		"position": Vector2(100.0, 200.0),
		"aim": Vector2.RIGHT,
		"time": float(tick) / 60.0,
		"tick": tick,
		"rng": rng,
		"budget": budget,
		"source_id": SOURCE_ID,
		"targets": [{"id": 900, "pos": Vector2(700.0, 200.0), "hp": 100.0}],
		"incoming": incoming,
	}


func _seeded_rng(seed_value: int) -> RandomNumberGenerator:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value
	return rng


func _drain_event_dicts(budget: EffectBudget) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for event in budget.drain():
		out.append(event.to_dict())
	return out


func _scripted_base_run(seed_value: int) -> Dictionary:
	var behaviour := MirrorEngineBehaviour.new(_definition())
	var budget := EffectBudget.new()
	var incoming: Array[Dictionary] = [
		_projectile(10, ProjectileClass.Kind.REFLECTABLE),
		_projectile(11, ProjectileClass.Kind.ABSORBABLE),
		_projectile(12, ProjectileClass.Kind.UNREFLECTABLE),
		_projectile(13, ProjectileClass.Kind.CANCELLABLE),
		_projectile(14, ProjectileClass.Kind.SPECIAL),
		_projectile(10, ProjectileClass.Kind.REFLECTABLE),
	]
	var ctx := _ctx(budget, 4, incoming, _seeded_rng(seed_value))
	behaviour.on_charge_stage(2, ctx)
	behaviour.on_tick(1.0 / 60.0, ctx)
	var events := _drain_event_dicts(budget)
	behaviour.on_reflect(EffectEvent.new())
	behaviour.on_fire(ctx)
	events.append_array(_drain_event_dicts(budget))
	return {"outputs": behaviour.outputs(), "events": events, "counters": behaviour.counters()}


func _released_volley(evolution_id: StringName) -> Array[Dictionary]:
	var behaviour := MirrorEngineBehaviour.new(_definition(), evolution_id)
	var budget := EffectBudget.new()
	var incoming: Array[Dictionary] = []
	var cap := int(behaviour.counters()["capture_cap"])
	for index in cap:
		var interaction := ProjectileClass.Kind.REFLECTABLE if index % 2 == 0 \
			else ProjectileClass.Kind.ABSORBABLE
		incoming.append(_projectile(100 + index, interaction))
	var ctx := _ctx(budget, 7, incoming, _seeded_rng(41))
	behaviour.on_tick(1.0 / 60.0, ctx)
	behaviour.on_fire(ctx)
	return behaviour.outputs()


func _assert_behaviour_bounds(behaviour: MirrorEngineBehaviour) -> void:
	var values := behaviour.counters()
	assert_lte(int(values["stored"]), int(values["capture_cap"]))
	assert_lte(int(values["seen_ids"]), int(values["seen_cap"]))
	assert_lte(int(values["pending_outputs"]), int(values["output_cap"]))
	assert_lte(float(values["stored_energy"]), float(values["energy_cap"]) + EPSILON)
	assert_lte(int(values["charge_stage"]), int(values["max_charge_stage"]))


func test_base_mechanic_runs_headless_and_is_deterministic() -> void:
	var first := _scripted_base_run(8128)
	var second := _scripted_base_run(8128)
	assert_eq(first, second, "identical scripted inputs and seed reproduce every output")
	var outputs: Array = first["outputs"]
	assert_eq(outputs.size(), 2, "only reflectable and absorbable projectiles are captured")
	var expected_damage := MirrorEngineBehaviour.BASE_CAPTURE_ENERGY \
		* float(MirrorEngineBehaviour.CHARGE_ENERGY_MULT[2]) \
		* MirrorEngineBehaviour.REFLECT_ENERGY_MULT * MirrorEngineBehaviour.DAMAGE_PER_ENERGY
	for output: Dictionary in outputs:
		assert_eq(output["kind"], &"mirror_counter")
		assert_eq(output["source_id"], SOURCE_ID)
		assert_eq(output["archetype_id"], &"mirror_engine")
		assert_almost_eq(float(output["damage"]), expected_damage, EPSILON)
		assert_eq(output["vel"], Vector2.RIGHT * MirrorEngineBehaviour.COUNTER_SPEED)
	assert_eq(int(first["counters"]["stored"]), 0, "firing empties the store")
	assert_eq(int(first["counters"]["pending_outputs"]), 0, "outputs() drains pending spawns")
	var events: Array = first["events"]
	assert_eq(events.size(), 3, "two cosmetic captures and one attributed gameplay volley")
	for index in 2:
		assert_true(bool(events[index]["cosmetic_only"]))
		assert_eq(events[index]["archetype_id"], "mirror_engine")
	var volley: Dictionary = events[2]
	assert_false(bool(volley["cosmetic_only"]))
	assert_eq(volley["source_id"], SOURCE_ID)
	assert_eq(volley["archetype_id"], "mirror_engine")
	assert_eq(volley["effect_id"], "mirror_counter_volley")
	assert_eq(volley["secondary_count"], 2)
	assert_almost_eq(float(volley["damage"]), expected_damage * 2.0, EPSILON)


func test_both_evolutions_change_the_outputs() -> void:
	var definition := _definition()
	var evolution_ids: Array[StringName] = []
	for evolution in definition.evolutions:
		evolution_ids.append(StringName(String(evolution["id"])))
	assert_true(evolution_ids.has(MirrorEngineBehaviour.PARALLAX_CHOIR))
	assert_true(evolution_ids.has(MirrorEngineBehaviour.SILVER_EVENTIDE))
	var base := _released_volley(&"")
	var choir := _released_volley(MirrorEngineBehaviour.PARALLAX_CHOIR)
	var eventide := _released_volley(MirrorEngineBehaviour.SILVER_EVENTIDE)
	assert_eq(base.size(), MirrorEngineBehaviour.BASE_CAPTURE_CAP)
	assert_ne(str(choir), str(base), "Parallax Choir changes the spawn request set")
	assert_ne(str(eventide), str(base), "Silver Eventide changes the spawn request set")
	var echoes: Array[Dictionary] = []
	for shot in choir:
		if shot["kind"] == &"mirror_echo":
			echoes.append(shot)
	assert_eq(choir.size(), 8 + echoes.size())
	assert_eq(echoes.size(), 2, "one echo per distinct captured interaction family")
	var families: Array[String] = []
	for echo in echoes:
		families.append(String(echo["family"]))
		assert_eq(echo["source_id"], SOURCE_ID)
		assert_almost_eq(float(echo["damage"]),
			4.0 * MirrorEngineBehaviour.DAMAGE_PER_ENERGY * 0.35, EPSILON)
	families.sort()
	assert_eq(families, ["absorbable", "reflectable"])
	assert_eq(eventide.size(), 1, "a full Silver Eventide store collapses into one lance")
	assert_eq(eventide[0]["kind"], &"mirror_lance")
	assert_true(bool(eventide[0]["piercing"]))
	assert_eq(eventide[0]["pierce"], MirrorEngineBehaviour.LANCE_PIERCE_COUNT)
	assert_almost_eq(float(eventide[0]["width"]), 28.0, EPSILON)
	assert_almost_eq(float(eventide[0]["damage"]),
		6.0 * MirrorEngineBehaviour.DAMAGE_PER_ENERGY * 1.4, EPSILON)
	assert_eq(eventide[0]["source_id"], SOURCE_ID)


func test_bounds_hold_under_a_flood_of_events() -> void:
	var behaviour := MirrorEngineBehaviour.new(_definition(), MirrorEngineBehaviour.PARALLAX_CHOIR)
	var budget := EffectBudget.new()
	var rng := _seeded_rng(991)
	var next_id := 1000
	var output_high_water := 0
	var drained_outputs := 0
	for tick in 40:
		var incoming: Array[Dictionary] = []
		var incoming_count := 100 if tick == 0 else 25
		for index in incoming_count:
			var interaction: int = ProjectileClass.ALL_KINDS[(tick + index) % ProjectileClass.ALL_KINDS.size()]
			incoming.append(_projectile(next_id, interaction))
			next_id += 1
		var ctx := _ctx(budget, tick, incoming, rng)
		behaviour.on_charge_stage(tick % 4, ctx)
		behaviour.on_tick(1.0 / 60.0, ctx)
		if tick % 3 == 0:
			behaviour.on_reflect(EffectEvent.new())
		behaviour.on_fire(ctx)
		output_high_water = maxi(output_high_water, int(behaviour.counters()["pending_outputs"]))
		if tick >= 12:
			drained_outputs += behaviour.outputs().size()
		assert_lte(budget.events_this_tick, budget.per_tick_events)
		assert_lte(budget.secondary_count, budget.max_secondaries)
		assert_lte(budget.peak_secondaries, budget.max_secondaries)
		assert_lte(budget.history().size(), budget.history_limit)
		assert_lte(budget.max_depth_seen, budget.max_trigger_depth)
		_assert_behaviour_bounds(behaviour)
		budget.drain()
		budget.release_secondaries(EffectBudget.MAX_SECONDARIES)
	assert_eq(next_id - 1000, 1075, "the flood supplied 1,075 projectiles")
	assert_lte(output_high_water, MirrorEngineBehaviour.MAX_PENDING_OUTPUTS)
	assert_gte(output_high_water, 60, "the pending-output cap actually engages")
	assert_gt(drained_outputs, 0)
	assert_lte(budget.pending_count(), EffectBudget.PER_TICK_EVENTS)


func test_snapshot_round_trips_and_swap_is_clean() -> void:
	var definition := _definition()
	var original := MirrorEngineBehaviour.new(definition, MirrorEngineBehaviour.PARALLAX_CHOIR)
	var original_budget := EffectBudget.new()
	var first_incoming: Array[Dictionary] = [_projectile(1, ProjectileClass.Kind.REFLECTABLE)]
	var first_ctx := _ctx(original_budget, 3, first_incoming, _seeded_rng(73))
	original.on_tick(1.0 / 60.0, first_ctx)
	original.on_fire(first_ctx)
	assert_eq(int(original.counters()["pending_outputs"]), 2)
	var incoming: Array[Dictionary] = [
		_projectile(2, ProjectileClass.Kind.REFLECTABLE),
		_projectile(3, ProjectileClass.Kind.ABSORBABLE),
		_projectile(9, ProjectileClass.Kind.UNREFLECTABLE),
		_projectile(2, ProjectileClass.Kind.REFLECTABLE),
	]
	var ctx := _ctx(original_budget, 4, incoming, _seeded_rng(74))
	original.on_charge_stage(1, ctx)
	original.on_tick(1.0 / 60.0, ctx)
	original.on_reflect(EffectEvent.new())
	var snapshot := original.snapshot()
	var parsed: Variant = JSON.parse_string(JSON.stringify(snapshot, "", true, true))
	assert_true(parsed is Dictionary, "the complete snapshot is JSON-safe")
	var restored := MirrorEngineBehaviour.new(definition, MirrorEngineBehaviour.PARALLAX_CHOIR)
	restored.restore(parsed as Dictionary)
	assert_eq(restored.snapshot(), snapshot, "JSON restore reproduces all live state")
	var restored_budget := EffectBudget.new()
	var next_incoming: Array[Dictionary] = [
		_projectile(3, ProjectileClass.Kind.ABSORBABLE),
		_projectile(4, ProjectileClass.Kind.REFLECTABLE),
	]
	original.on_tick(1.0 / 60.0, _ctx(original_budget, 5, next_incoming, _seeded_rng(75)))
	restored.on_tick(1.0 / 60.0, _ctx(restored_budget, 5, next_incoming, _seeded_rng(75)))
	original.on_fire(_ctx(original_budget, 5, [], _seeded_rng(76)))
	restored.on_fire(_ctx(restored_budget, 5, [], _seeded_rng(76)))
	var expected_outputs := original.outputs()
	var restored_outputs := restored.outputs()
	assert_eq(restored_outputs, expected_outputs, "restore reproduces pending and future outputs")
	assert_eq(restored_outputs.size(), 7, "duplicate captures remain suppressed after restore")
	original.on_swap(false)
	assert_true(original.outputs().is_empty())
	assert_eq(original.snapshot(), MirrorEngineBehaviour.new(definition,
		MirrorEngineBehaviour.PARALLAX_CHOIR).snapshot(), "swap-out matches a fresh behaviour")
	_assert_behaviour_bounds(original)
	original.on_fire(_ctx(original_budget, 6, [], _seeded_rng(77)))
	assert_true(original.outputs().is_empty(), "swap-out cannot release a stale volley")
