extends GutTest
## EVO-WPN-SOLAR: deterministic charged beam, authored evolutions and bounds.

const SEED := 7319
const SOURCE_ID := 41
const EPSILON := 0.0001


func _solar_definition() -> ArchetypeDef:
	var library := ArchetypeLibrary.load_dir()
	assert_eq(library.validation_errors().size(), 0, "\n".join(library.validation_errors()))
	var definition := library.get_def(&"solar_lance")
	assert_not_null(definition)
	assert_eq(definition.charge_affinity, ArchetypeDef.Affinity.TRANSFORMS)
	assert_eq(definition.evolutions.size(), 2)
	return definition


func _behaviour(evolution_id: StringName) -> SolarLanceBehaviour:
	var behaviour := SolarLanceBehaviour.new(_solar_definition(), evolution_id)
	assert_eq(behaviour.evolution_id(), evolution_id)
	return behaviour


func _rng(seed_value: int = SEED) -> RandomNumberGenerator:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value
	return rng


func _targets() -> Array[Dictionary]:
	return [
		{"id": 1, "pos": Vector2(220.0, 0.0), "hp": 100.0},
		{"id": 2, "pos": Vector2(220.0, 9.0), "hp": 100.0},
		{"id": 3, "pos": Vector2(40.0, 180.0), "hp": 100.0},
	]


func _context(budget: EffectBudget, rng: RandomNumberGenerator, tick: int, now: float,
		aim: Vector2, targets: Array[Dictionary], incoming: Array[Dictionary] = []) -> Dictionary:
	return {
		"position": Vector2.ZERO,
		"aim": aim,
		"time": now,
		"tick": tick,
		"rng": rng,
		"budget": budget,
		"source_id": SOURCE_ID,
		"targets": targets,
		"incoming": incoming,
	}


func _kill_event() -> EffectEvent:
	var event := EffectEvent.new()
	event.source_id = SOURCE_ID
	event.archetype_id = &"solar_lance"
	event.effect_id = &"beam"
	event.target_id = 1
	event.damage = 100.0
	event.damage_kind = &"solar_lance_beam"
	return event


func _scripted_run(evolution_id: StringName, send_kill: bool) -> Dictionary:
	var behaviour := _behaviour(evolution_id)
	var budget := EffectBudget.new()
	var rng := _rng()
	var record := {"outputs": [], "events": [], "final_snapshot": {}}
	var steps: Array[Dictionary] = [
		{"tick": 0, "time": 0.0, "dt": 0.0, "stage": 1, "aim": Vector2.RIGHT},
		{"tick": 1, "time": 0.25, "dt": 0.25, "stage": 2, "aim": Vector2(1.0, 0.2).normalized()},
		{"tick": 2, "time": 0.7, "dt": 0.45, "stage": 3, "aim": Vector2(1.0, -0.2).normalized()},
		{"tick": 3, "time": 1.4, "dt": 0.7, "stage": 3, "aim": Vector2.RIGHT, "fire": true},
		{"tick": 4, "time": 1.5, "dt": 0.1, "stage": -1, "aim": Vector2.DOWN},
		{"tick": 5, "time": 1.6, "dt": 0.1, "stage": -1, "aim": Vector2.DOWN},
	]
	for step in steps:
		var tick := int(step["tick"])
		budget.begin_tick(tick)
		var ctx := _context(budget, rng, tick, float(step["time"]), step["aim"] as Vector2, _targets())
		var stage := int(step["stage"])
		if stage >= 0:
			behaviour.on_charge_stage(stage, ctx)
		if bool(step.get("fire", false)):
			behaviour.on_fire(ctx)
			if send_kill:
				behaviour.on_kill(_kill_event())
		behaviour.on_tick(float(step["dt"]), ctx)
		record["outputs"].append_array(behaviour.outputs())
		for event in budget.drain():
			record["events"].append(event.to_dict())
	record["final_snapshot"] = behaviour.snapshot()
	record["counters"] = behaviour.counters()
	record["budget_counters"] = budget.counters()
	return record


func _damaging_events(record: Dictionary, effect_id: StringName = &"") -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for event in record["events"] as Array:
		var row := event as Dictionary
		if float(row["damage"]) > 0.0 and (effect_id == &"" or StringName(String(row["effect_id"])) == effect_id):
			out.append(row)
	return out


func _target_ids(events: Array[Dictionary]) -> Array[int]:
	var ids: Array[int] = []
	for event in events:
		ids.append(int(event["target_id"]))
	ids.sort()
	return ids


func _kinds(outputs: Array) -> Array[StringName]:
	var kinds: Array[StringName] = []
	for output in outputs:
		kinds.append(StringName(String((output as Dictionary)["kind"])))
	return kinds


func test_base_mechanic_runs_headless_and_is_deterministic() -> void:
	var first := _scripted_run(&"", false)
	var second := _scripted_run(&"", false)
	assert_eq(JSON.stringify(first), JSON.stringify(second), "identical scripted inputs and seed replay exactly")
	assert_eq(first["outputs"].size(), 1)
	var beam := first["outputs"][0] as Dictionary
	assert_eq(StringName(String(beam["kind"])), SolarLanceBehaviour.BEAM_EFFECT)
	assert_eq(int(beam["stage"]), 3)
	assert_true(bool(beam["overload"]))
	assert_almost_eq(float(beam["length"]), SolarLanceBehaviour.BASE_LENGTH * 1.8, EPSILON)
	assert_almost_eq(float(beam["width"]), SolarLanceBehaviour.BASE_WIDTH * 1.8, EPSILON)
	assert_almost_eq(float(beam["damage_per_tick"]), SolarLanceBehaviour.BASE_DAMAGE_PER_TICK * 4.2, EPSILON)
	assert_almost_eq(float(beam["ttl"]), SolarLanceBehaviour.OVERLOAD_BEAM_SECONDS, EPSILON)
	var hits := _damaging_events(first, SolarLanceBehaviour.BEAM_EFFECT)
	assert_gt(hits.size(), 0)
	assert_eq(_target_ids(hits), [1, 1], "overload locks aim right despite down input and misses the y=9 target")
	for event in hits:
		assert_eq(int(event["source_id"]), SOURCE_ID)
		assert_eq(StringName(String(event["archetype_id"])), &"solar_lance")
		assert_eq(StringName(String(event["damage_kind"])), SolarLanceBehaviour.BEAM_DAMAGE)
		assert_almost_eq(float(event["damage"]), float(beam["damage_per_tick"]), EPSILON)
	var tracking := _behaviour(&"")
	var budget := EffectBudget.new()
	budget.begin_tick(0)
	var ctx := _context(budget, _rng(), 0, 0.0, Vector2.RIGHT, _targets())
	tracking.on_charge_stage(2, ctx)
	tracking.on_fire(ctx)
	budget.begin_tick(1)
	ctx = _context(budget, _rng(), 1, 0.1, Vector2.DOWN, _targets())
	tracking.on_tick(0.1, ctx)
	var state := tracking.snapshot()
	var encoded_aim := (state["beam"] as Dictionary)["aim"] as Dictionary
	var coordinates := encoded_aim["__v2"] as Array
	var aim := Vector2(float(coordinates[0]), float(coordinates[1]))
	assert_almost_eq(Vector2.RIGHT.angle_to(aim), SolarLanceBehaviour.AIM_SPEED_RADIANS_PER_SECOND * 0.1, EPSILON,
		"non-overload commitment rotates only at its angular cap")


func test_both_evolutions_change_the_outputs() -> void:
	var base := _scripted_run(&"", true)
	var heliocentric := _scripted_run(SolarLanceBehaviour.HELIOCENTRIC_OATH, true)
	var corona := _scripted_run(SolarLanceBehaviour.CORONA_REQUIEM, true)
	assert_ne(JSON.stringify(base["outputs"]), JSON.stringify(heliocentric["outputs"]))
	assert_ne(JSON.stringify(base["outputs"]), JSON.stringify(corona["outputs"]))
	assert_true(_kinds(heliocentric["outputs"]).has(SolarLanceBehaviour.SUNLINE_EFFECT))
	var repeats := _damaging_events(heliocentric, SolarLanceBehaviour.SUNLINE_EFFECT)
	assert_gt(repeats.size(), 0)
	for event in repeats:
		assert_eq(int(event["generation"]), 1)
		assert_eq(int(event["secondary_count"]), 0)
		assert_almost_eq(float(event["damage"]), SolarLanceBehaviour.BASE_DAMAGE_PER_TICK * 4.2 * 0.25, EPSILON)
		assert_eq((event["ancestry"] as Array).size(), 1, "the repeat names its beam root and starts no new chain")
	var base_ids := _target_ids(_damaging_events(base, SolarLanceBehaviour.BEAM_EFFECT))
	var corona_hits := _damaging_events(corona, SolarLanceBehaviour.BEAM_EFFECT)
	assert_eq(base_ids, [1, 1])
	assert_true(_target_ids(corona_hits).has(2), "one attributed full-commitment kill widens onto the y=9 target")
	var base_beam := base["outputs"][0] as Dictionary
	var corona_beam := corona["outputs"][0] as Dictionary
	assert_gt(float(corona_beam["ttl"]), float(base_beam["ttl"]), "Corona uses its authored commit_seconds")


func test_bounds_hold_under_a_flood_of_events() -> void:
	var targets: Array[Dictionary] = []
	var incoming: Array[Dictionary] = []
	for i in 512:
		targets.append({"id": i + 1, "pos": Vector2(20.0 + float(i % 40) * 10.0, float(i % 17) - 8.0), "hp": 1000.0})
		incoming.append({
			"id": i + 1,
			"pos": Vector2(float(i), 0.0),
			"vel": Vector2.LEFT * 100.0,
			"interaction": ProjectileClass.ALL_KINDS[i % ProjectileClass.ALL_KINDS.size()],
		})
	for evolution_id: StringName in [SolarLanceBehaviour.HELIOCENTRIC_OATH, SolarLanceBehaviour.CORONA_REQUIEM]:
		var behaviour := _behaviour(evolution_id)
		var budget := EffectBudget.new()
		var rng := _rng()
		var max_outputs := 0
		var max_active_lines := 0
		var max_pending_lines := 0
		var max_submitted := 0
		var max_budget_events := 0
		var max_secondaries := 0
		var max_pending_budget := 0
		for tick in 180:
			var now := float(tick) * 0.1
			budget.begin_tick(tick)
			var ctx := _context(budget, rng, tick, now, Vector2.RIGHT, targets, incoming)
			behaviour.on_charge_stage(3, ctx)
			behaviour.on_fire(ctx)
			behaviour.on_tick(0.1, ctx)
			var kill := _kill_event()
			for event_index in 256:
				behaviour.on_kill(kill)
			var live := behaviour.counters()
			max_outputs = maxi(max_outputs, int(live["pending_outputs"]))
			max_active_lines = maxi(max_active_lines, int(live["active_sunlines"]))
			max_pending_lines = maxi(max_pending_lines, int(live["pending_sunlines"]))
			max_submitted = maxi(max_submitted, int(live["submitted_this_tick"]))
			assert_eq(int(live["targets_seen"]), SolarLanceBehaviour.MAX_TARGETS_PER_TICK)
			assert_eq(int(live["incoming_seen"]), SolarLanceBehaviour.MAX_INCOMING_PER_TICK)
			behaviour.outputs()
			budget.drain()
			var budget_live := budget.counters()
			max_budget_events = maxi(max_budget_events, int(budget_live["events_this_tick"]))
			max_secondaries = maxi(max_secondaries, int(budget_live["secondaries"]))
			max_pending_budget = maxi(max_pending_budget, int(budget_live["pending"]))
		assert_lte(max_outputs, SolarLanceBehaviour.MAX_PENDING_OUTPUTS)
		assert_lte(max_active_lines, SolarLanceBehaviour.MAX_ACTIVE_SUNLINES)
		assert_lte(max_pending_lines, SolarLanceBehaviour.MAX_PENDING_SUNLINES)
		assert_lte(max_submitted, SolarLanceBehaviour.MAX_SUBMISSIONS_PER_TICK)
		assert_lte(max_budget_events, EffectBudget.PER_TICK_EVENTS)
		assert_lte(max_secondaries, EffectBudget.MAX_SECONDARIES)
		assert_lte(max_pending_budget, EffectBudget.PER_TICK_EVENTS)
		assert_lte(budget.history().size(), EffectBudget.HISTORY_SIZE)
		assert_lte(budget.max_depth_seen, EffectBudget.MAX_TRIGGER_DEPTH)
		behaviour.on_swap(false)
		assert_eq(budget.secondary_count, 0)


func test_snapshot_round_trips_and_swap_is_clean() -> void:
	var original := _behaviour(SolarLanceBehaviour.HELIOCENTRIC_OATH)
	var original_budget := EffectBudget.new()
	var rng := _rng()
	for tick in 2:
		original_budget.begin_tick(tick)
		var ctx := _context(original_budget, rng, tick, float(tick) * 0.1, Vector2.RIGHT, _targets())
		if tick == 0:
			original.on_charge_stage(3, ctx)
			original.on_fire(ctx)
		original.on_tick(0.1, ctx)
		original_budget.drain()
	assert_eq(original.counters()["active_sunlines"], 1)
	assert_eq(original.counters()["pending_outputs"], 2)
	var encoded := JSON.stringify(original.snapshot(), "", true, true)
	var decoded: Variant = JSON.parse_string(encoded)
	assert_true(decoded is Dictionary)
	var restored := _behaviour(SolarLanceBehaviour.HELIOCENTRIC_OATH)
	var restored_budget := EffectBudget.new()
	restored_budget.secondary_count = original_budget.secondary_count
	restored.restore(decoded as Dictionary)
	var restored_outputs := restored.outputs()
	var original_outputs := original.outputs()
	assert_eq(restored_outputs, original_outputs, "JSON-safe restore reproduces the queued spawn requests")
	original_budget.begin_tick(2)
	restored_budget.begin_tick(2)
	var original_ctx := _context(original_budget, rng, 2, 0.2, Vector2.DOWN, _targets())
	var restored_ctx := _context(restored_budget, rng, 2, 0.2, Vector2.DOWN, _targets())
	original.on_tick(0.1, original_ctx)
	restored.on_tick(0.1, restored_ctx)
	var original_events := original_budget.drain()
	var restored_events := restored_budget.drain()
	assert_eq(original_events.size(), restored_events.size())
	for i in original_events.size():
		var original_dict := original_events[i].to_dict()
		var restored_dict := restored_events[i].to_dict()
		assert_eq(original_dict, restored_dict)
	assert_eq(restored.outputs(), original.outputs())
	assert_eq(restored.counters(), original.counters())
	original.on_swap(false)
	assert_true(original.outputs().is_empty())
	var cleared := original.counters()
	for key in cleared:
		assert_eq(int(cleared[key]), 0, "%s has no live state after swap-out" % key)
	assert_eq(original_budget.secondary_count, 0)
	assert_eq((original.snapshot()["beam"] as Dictionary).size(), 0)
	restored.on_swap(false)
	assert_eq(restored_budget.secondary_count, 0)
