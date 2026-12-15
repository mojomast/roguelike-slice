extends GutTest
## EVO-WPN-CHRONO: Chrono Fracture A10 behaviour contract tests.

const CHRONO_ID: StringName = &"chrono_fracture"


func _chrono_def() -> ArchetypeDef:
	var library := ArchetypeLibrary.load_dir()
	assert_eq(library.validation_errors().size(), 0, "catalog validates")
	var def := library.get_def(CHRONO_ID)
	assert_not_null(def, "chrono_fracture loads from the real library")
	return def


func _make_ctx(pos: Vector2, aim: Vector2, tick: int, rng: RandomNumberGenerator,
		budget: EffectBudget, source_id: int = 7) -> Dictionary:
	return {
		"position": pos,
		"aim": aim,
		"time": float(tick) / 60.0,
		"tick": tick,
		"rng": rng,
		"budget": budget,
		"source_id": source_id,
		"targets": [
			{"id": 3, "pos": Vector2(200.0, 100.0), "hp": 50.0},
			{"id": 4, "pos": Vector2(600.0, 400.0), "hp": 80.0},
		],
		"incoming": [
			{"id": 9, "pos": Vector2(300.0, 100.0), "vel": Vector2(-100.0, 0.0),
				"interaction": ProjectileClass.Kind.CANCELLABLE},
		],
	}


func _output_signature(outputs: Array[Dictionary]) -> Array:
	var rows: Array = []
	for output in outputs:
		var pos: Vector2 = _vec2(output.get("pos", Vector2.ZERO))
		var vel: Vector2 = _vec2(output.get("vel", Vector2.ZERO))
		rows.append({
			"kind": String(output.get("kind", &"")),
			"pos": [pos.x, pos.y],
			"vel": [vel.x, vel.y],
			"damage": float(output.get("damage", 0.0)),
			"ttl": float(output.get("ttl", 0.0)),
			"echo": bool(output.get("echo", false)),
			"source_id": int(output.get("source_id", 0)),
			"target_id": int(output.get("target_id", 0)),
			"origin_tick": int(output.get("origin_tick", 0)),
			"charge_stage": int(output.get("charge_stage", 0)),
		})
	return rows


func _event_signature(events: Array[EffectEvent]) -> Array:
	var rows: Array = []
	for event in events:
		var ancestry: Array = []
		for pair in event.ancestry:
			ancestry.append({
				"archetype_id": String(pair.get("archetype_id", "")),
				"effect_id": String(pair.get("effect_id", "")),
			})
		var payload: Dictionary = {}
		for key in event.payload.keys():
			var value: Variant = event.payload[key]
			if value is Vector2:
				payload[String(key)] = [value.x, value.y]
			else:
				payload[String(key)] = value
		rows.append({
			"source_id": event.source_id,
			"archetype_id": String(event.archetype_id),
			"effect_id": String(event.effect_id),
			"generation": event.generation,
			"tick": event.tick,
			"sequence": event.sequence,
			"target_id": event.target_id,
			"damage": event.damage,
			"damage_kind": String(event.damage_kind),
			"secondary_count": event.secondary_count,
			"cosmetic_only": event.cosmetic_only,
			"ancestry": ancestry,
			"payload": payload,
		})
	return rows


func _scripted_run(def: ArchetypeDef, seed_value: int, evolutions: Array[StringName] = [],
		kill_echoes: bool = false, charged_fire: bool = false) -> Dictionary:
	var behaviour := ChronoFractureBehaviour.new(def)
	behaviour.select_evolutions(evolutions)
	var budget := EffectBudget.new()
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value
	var fire_ticks: Array[int] = [0, 8, 16, 24]
	var events: Array[EffectEvent] = []
	for tick in range(0, 90):
		budget.begin_tick(tick)
		var ctx := _make_ctx(Vector2(100.0 + float(tick), 200.0),
			Vector2.RIGHT.rotated(float(tick) * 0.01), tick, rng, budget)
		if fire_ticks.has(tick):
			var fire_ctx: Dictionary = ctx.duplicate()
			fire_ctx["damage"] = 10.0 + float(fire_ticks.find(tick)) * 2.0
			if charged_fire and tick == 8:
				fire_ctx["charge_stage"] = 2
			behaviour.on_fire(fire_ctx)
		behaviour.on_tick(1.0 / 60.0, ctx)
		var accepted := budget.drain()
		for event in accepted:
			events.append(event)
			if kill_echoes:
				behaviour.on_kill(event)
		budget.release_secondaries(accepted.size())
	return {
		"behaviour": behaviour,
		"budget": budget,
		"outputs": behaviour.outputs(),
		"events": events,
		"counters": behaviour.counters(),
	}


func test_base_mechanic_runs_headless_and_is_deterministic() -> void:
	var def := _chrono_def()
	assert_not_null(def)
	var first := _scripted_run(def, 1234)
	var second := _scripted_run(def, 1234)
	var outputs: Array[Dictionary] = first["outputs"]
	assert_eq(outputs.size(), 4, "four recorded fires replay after the delay")
	assert_eq(_output_signature(outputs), _output_signature(second["outputs"]),
		"same seed and inputs produce identical spawn requests")
	assert_eq(JSON.stringify(_event_signature(first["events"])),
		JSON.stringify(_event_signature(second["events"])),
		"same seed and inputs produce identical effect events")
	var first_output: Dictionary = outputs[0]
	assert_eq(first_output.get("kind"), &"echo_shot")
	assert_eq(first_output.get("echo"), true)
	assert_eq(_vec2(first_output.get("pos")), Vector2(100.0, 200.0))
	assert_eq(_vec2(first_output.get("vel")), Vector2(640.0, 0.0))
	assert_almost_eq(float(first_output.get("damage")), 5.0, 0.0001,
		"base echo damage is reduced by the echo scale")
	assert_eq(int(first_output.get("origin_tick")), 0)
	assert_eq(int(first_output.get("source_id")), 7)
	assert_eq(int(first_output.get("target_id")), 3, "nearest recorded target is attributed")
	var events: Array[EffectEvent] = first["events"]
	assert_eq(events.size(), 4)
	var event: EffectEvent = events[0]
	assert_eq(event.archetype_id, &"chrono_fracture")
	assert_eq(event.source_id, 7)
	assert_eq(event.generation, 1)
	assert_eq(event.effect_id, &"chrono_echo_spawn")
	assert_eq(event.damage_kind, &"chrono_echo")
	assert_eq(event.payload.get("echo"), true)
	assert_almost_eq(event.damage, 5.0, 0.0001)
	var cycle_budget := EffectBudget.new()
	cycle_budget.begin_tick(0)
	var recursive := event.derive(&"chrono_echo_spawn")
	assert_eq(cycle_budget.submit(recursive), EffectBudget.REFUSED,
		"a recursively derived echo is refused by the budget cycle guard")
	assert_eq(cycle_budget.cycle_refusal_count, 1)
	var behaviour: ChronoFractureBehaviour = first["behaviour"]
	var history_before := behaviour.history_size()
	var budget := EffectBudget.new()
	var rng := RandomNumberGenerator.new()
	rng.seed = 1234
	var echo_ctx := _make_ctx(Vector2(10.0, 10.0), Vector2.UP, 100, rng, budget)
	echo_ctx["echo"] = true
	echo_ctx["damage"] = 99.0
	behaviour.on_fire(echo_ctx)
	assert_eq(behaviour.history_size(), history_before, "flagged echoes are never recorded")
	assert_eq(int(behaviour.counters()["echo_inputs_rejected"]), 1)


func test_both_evolutions_change_the_outputs() -> void:
	var def := _chrono_def()
	assert_not_null(def)
	var base := _scripted_run(def, 1234, [], false, true)
	var base_outputs: Array[Dictionary] = base["outputs"]
	assert_eq(base_outputs.size(), 4)
	var palimpsest := _scripted_run(def, 1234, [&"palimpsest_protocol"], false, true)
	var palimpsest_outputs: Array[Dictionary] = palimpsest["outputs"]
	assert_eq(palimpsest_outputs.size(), 3,
		"the charged attack is stamped instead of extending the history")
	assert_ne(_output_signature(palimpsest_outputs), _output_signature(base_outputs),
		"palimpsest_protocol measurably changes the replay")
	assert_almost_eq(float(palimpsest_outputs[0].get("damage")), 12.0 * 0.6, 0.0001,
		"stamp uses overwrite_damage_scale")
	assert_eq(int(palimpsest_outputs[0].get("origin_tick")), 8)
	assert_eq(int(palimpsest_outputs[0].get("charge_stage")), 2)
	var stamp_events: Array[EffectEvent] = palimpsest["events"]
	assert_eq(bool(stamp_events[0].payload.get("stamped", false)), true)
	var last_tuesday := _scripted_run(def, 1234, [&"last_tuesday_paradox"], true, false)
	var last_outputs: Array[Dictionary] = last_tuesday["outputs"]
	assert_eq(last_outputs.size(), 4)
	assert_ne(_output_signature(last_outputs), _output_signature(base_outputs),
		"last_tuesday_paradox measurably changes the replay")
	assert_almost_eq(float(last_outputs[0].get("damage")), 10.0 * 0.45, 0.0001,
		"last_tuesday_paradox uses echo_damage_scale")
	var base_events: Array[EffectEvent] = base["events"]
	var last_events: Array[EffectEvent] = last_tuesday["events"]
	var base_last_spawn: int = int(base_events[base_events.size() - 1].payload.get("spawn_tick", -1))
	var last_spawn_ticks: Array[int] = []
	for event in last_events:
		last_spawn_ticks.append(int(event.payload.get("spawn_tick", -1)))
	assert_lt(last_spawn_ticks[last_spawn_ticks.size() - 1], base_last_spawn,
		"a replay kill advances the oldest unplayed echo to the next tick")
	assert_eq(last_spawn_ticks[1], last_spawn_ticks[0] + 1,
		"advancement lands on the next tick")
	assert_eq(int(last_tuesday["behaviour"].counters()["advances_this_replay"]) <= 1, true)
	var charge_stage := _scripted_run(def, 1234, [])
	var staged: ChronoFractureBehaviour = charge_stage["behaviour"]
	var stage_cap_before := staged.effective_history_cap()
	staged.on_charge_stage(3, {})
	assert_gt(staged.effective_history_cap(), stage_cap_before,
		"charge stages lengthen the recorded window")
	staged.on_charge_stage(ChronoFractureBehaviour.MAX_CHARGE_STAGE + 5, {})
	var capped := staged.effective_history_cap()
	assert_eq(capped, ChronoFractureBehaviour.MAX_HISTORY_EVENTS,
		"the charged window stops at the hard cap")
	staged.on_charge_stage(ChronoFractureBehaviour.MAX_CHARGE_STAGE + 10, {})
	assert_eq(staged.effective_history_cap(), capped, "the hard cap cannot be exceeded")


func test_bounds_hold_under_a_flood_of_events() -> void:
	var def := _chrono_def()
	assert_not_null(def)
	var behaviour := ChronoFractureBehaviour.new(def)
	behaviour.select_evolutions([&"palimpsest_protocol", &"last_tuesday_paradox"])
	var budget := EffectBudget.new()
	var rng := RandomNumberGenerator.new()
	rng.seed = 99
	for tick in range(0, 300):
		budget.begin_tick(tick)
		var incoming: Array = []
		for j in range(8):
			incoming.append({
				"id": 100 + j,
				"pos": Vector2(float(tick + j), 50.0),
				"vel": Vector2(-60.0, 20.0),
				"interaction": ProjectileClass.Kind.CANCELLABLE,
			})
		var ctx := _make_ctx(Vector2(float(tick % 50), float(tick % 40)),
			Vector2.RIGHT.rotated(float(tick) * 0.2), tick, rng, budget)
		ctx["incoming"] = incoming
		behaviour.on_charge_stage(4 + tick % 5, ctx)
		behaviour.on_tick(1.0 / 60.0, ctx)
		var accepted := budget.drain()
		for event in accepted:
			behaviour.on_kill(event)
		budget.release_secondaries(accepted.size())
		if tick % 2 == 0:
			var fire_ctx: Dictionary = ctx.duplicate()
			fire_ctx["position"] = Vector2(float(tick), 100.0)
			fire_ctx["damage"] = 10.0 + float(tick % 7)
			fire_ctx["charge_stage"] = 0
			behaviour.on_fire(fire_ctx)
		for i in range(1, 4):
			var stamp_ctx: Dictionary = ctx.duplicate()
			stamp_ctx["position"] = Vector2(float(tick * 4 + i), 100.0)
			stamp_ctx["damage"] = 10.0 + float(i)
			stamp_ctx["charge_stage"] = 1 + i
			behaviour.on_fire(stamp_ctx)
		if tick % 7 == 0:
			var echo_ctx: Dictionary = ctx.duplicate()
			echo_ctx["echo"] = true
			behaviour.on_fire(echo_ctx)
		if tick % 10 == 0:
			_assert_flood_bounds(behaviour, budget)
	_assert_flood_bounds(behaviour, budget)
	var counters := behaviour.counters()
	assert_gt(int(counters["fire_seen"]), 1000, "flood ran hundreds of events")
	assert_gt(int(counters["recorded_total"]), 100)
	assert_gt(int(counters["overwritten_total"]), 0, "ring buffer overwrites oldest history")
	assert_gt(int(counters["echo_emitted_total"]), 32)
	assert_gt(int(counters["outputs_dropped_total"]), 0, "output queue stays bounded")
	assert_gt(int(counters["echo_inputs_rejected"]), 0)
	assert_gt(int(counters["stamps_set_total"]), 100)
	assert_eq(behaviour.outputs().size(), ChronoFractureBehaviour.MAX_OUTPUTS)
	assert_lte(int(counters["max_history_seen"]), ChronoFractureBehaviour.MAX_HISTORY_EVENTS)
	assert_lte(int(counters["max_outputs_seen"]), ChronoFractureBehaviour.MAX_OUTPUTS)
	var snap_text := JSON.stringify(behaviour.snapshot())
	assert_true(JSON.parse_string(snap_text) != null, "flood state remains snapshot-safe")
	var budget_counters := budget.counters()
	assert_lte(int(budget_counters["secondaries"]), budget.max_secondaries)
	assert_lte(int(budget_counters["peak_secondaries"]), budget.max_secondaries)
	assert_lte(int(budget_counters["events_this_tick"]), budget.per_tick_events)
	assert_lte(int(budget_counters["max_depth_seen"]), budget.max_trigger_depth)
	assert_lte(int(budget_counters["history"]), budget.history_limit)


func test_snapshot_round_trips_and_swap_is_clean() -> void:
	var def := _chrono_def()
	assert_not_null(def)
	var a := ChronoFractureBehaviour.new(def)
	a.select_evolutions([&"palimpsest_protocol"])
	a.on_charge_stage(2, {})
	var rng := RandomNumberGenerator.new()
	rng.seed = 5
	var budget_a := EffectBudget.new()
	for tick in range(0, 21):
		budget_a.begin_tick(tick)
		var ctx := _make_ctx(Vector2(50.0 + float(tick), 80.0), Vector2.RIGHT,
			tick, rng, budget_a)
		if tick == 0:
			var normal_ctx: Dictionary = ctx.duplicate()
			normal_ctx["damage"] = 20.0
			normal_ctx["charge_stage"] = 0
			a.on_fire(normal_ctx)
		if tick == 5:
			var charged_ctx: Dictionary = ctx.duplicate()
			charged_ctx["damage"] = 30.0
			charged_ctx["charge_stage"] = 3
			a.on_fire(charged_ctx)
		a.on_tick(1.0 / 60.0, ctx)
		var accepted := budget_a.drain()
		budget_a.release_secondaries(accepted.size())
	assert_true(a.outputs().is_empty(), "mid-flight snapshot has no replay yet")
	assert_true(a.has_pending_stamp())
	var snapshot := a.snapshot()
	var json_text := JSON.stringify(snapshot)
	var parsed_value: Variant = JSON.parse_string(json_text)
	assert_true(typeof(parsed_value) == TYPE_DICTIONARY, "snapshot is JSON-safe")
	var parsed: Dictionary = parsed_value as Dictionary
	parsed["unknown_future_key"] = {"ignored": true}
	var restored := ChronoFractureBehaviour.new(def)
	restored.restore(parsed)
	var budget_r := EffectBudget.new()
	var rng_b := RandomNumberGenerator.new()
	rng_b.seed = 5
	for tick in range(21, 90):
		budget_a.begin_tick(tick)
		budget_r.begin_tick(tick)
		var ctx_a := _make_ctx(Vector2(50.0 + float(tick), 80.0), Vector2.RIGHT,
			tick, rng, budget_a)
		var ctx_r := _make_ctx(Vector2(50.0 + float(tick), 80.0), Vector2.RIGHT,
			tick, rng_b, budget_r)
		a.on_tick(1.0 / 60.0, ctx_a)
		restored.on_tick(1.0 / 60.0, ctx_r)
		var accepted_a := budget_a.drain()
		var accepted_r := budget_r.drain()
		budget_a.release_secondaries(accepted_a.size())
		budget_r.release_secondaries(accepted_r.size())
	assert_false(a.outputs().is_empty())
	assert_eq(_output_signature(restored.outputs()), _output_signature(a.outputs()),
		"restored state reproduces the next outputs")
	assert_eq(restored.history_size(), a.history_size())
	assert_eq(int(restored.counters()["echo_emitted_total"]),
		int(a.counters()["echo_emitted_total"]))
	var swapped := ChronoFractureBehaviour.new(def)
	var budget_s := EffectBudget.new()
	var rng_s := RandomNumberGenerator.new()
	rng_s.seed = 11
	for tick in range(0, 30):
		budget_s.begin_tick(tick)
		var ctx_s := _make_ctx(Vector2(10.0, 20.0), Vector2.RIGHT, tick, rng_s, budget_s)
		if tick == 0:
			var fire_s: Dictionary = ctx_s.duplicate()
			fire_s["damage"] = 15.0
			swapped.on_fire(fire_s)
		swapped.on_tick(1.0 / 60.0, ctx_s)
		var accepted_s := budget_s.drain()
		budget_s.release_secondaries(accepted_s.size())
	assert_false(swapped.outputs().is_empty())
	swapped.on_swap(false)
	assert_true(swapped.outputs().is_empty(), "swap-out clears live outputs")
	assert_eq(swapped.history_size(), 0)
	assert_eq(swapped.pending_echo_count(), 0)
	assert_false(swapped.has_pending_stamp())
	assert_eq(swapped.current_charge_stage(), 0)
	var after_snapshot := swapped.snapshot()
	assert_eq((after_snapshot.get("outputs", []) as Array).size(), 0)
	assert_eq((after_snapshot.get("history", []) as Array).size(), 0)
	assert_true(after_snapshot.get("stamp", null) == null)
	var budget_after := EffectBudget.new()
	var rng_after := RandomNumberGenerator.new()
	rng_after.seed = 3
	var stray_events := 0
	for tick in range(0, 60):
		budget_after.begin_tick(tick)
		var ctx_after := _make_ctx(Vector2(5.0, 5.0), Vector2.RIGHT,
			tick, rng_after, budget_after)
		swapped.on_tick(1.0 / 60.0, ctx_after)
		var accepted_after := budget_after.drain()
		stray_events += accepted_after.size()
		budget_after.release_secondaries(accepted_after.size())
	assert_eq(stray_events, 0, "swapped-out behaviour leaves no dangling submissions")
	assert_true(swapped.outputs().is_empty())
	assert_eq(swapped.history_size(), 0)
	var stamp_test := ChronoFractureBehaviour.new(def)
	stamp_test.set_evolution(&"palimpsest_protocol")
	var stamp_ctx := _make_ctx(Vector2(1.0, 2.0), Vector2.RIGHT, 0, rng_after, budget_after)
	stamp_ctx["damage"] = 25.0
	stamp_ctx["charge_stage"] = 2
	stamp_test.on_fire(stamp_ctx)
	assert_true(stamp_test.has_pending_stamp())
	stamp_test.on_swap(false)
	assert_false(stamp_test.has_pending_stamp(), "swap-out clears a pending stamp")
	swapped.on_swap(true)
	var live_budget := EffectBudget.new()
	var live_rng := RandomNumberGenerator.new()
	live_rng.seed = 4
	for tick in range(100, 135):
		live_budget.begin_tick(tick)
		var live_ctx := _make_ctx(Vector2(30.0, 40.0), Vector2.RIGHT,
			tick, live_rng, live_budget)
		if tick == 100:
			var live_fire: Dictionary = live_ctx.duplicate()
			live_fire["damage"] = 12.0
			swapped.on_fire(live_fire)
		swapped.on_tick(1.0 / 60.0, live_ctx)
		var live_accepted := live_budget.drain()
		live_budget.release_secondaries(live_accepted.size())
	assert_eq(swapped.outputs().size(), 1, "swap-in works cleanly again")


func _assert_flood_bounds(behaviour: ChronoFractureBehaviour, budget: EffectBudget) -> void:
	assert_lte(behaviour.history_size(), ChronoFractureBehaviour.MAX_HISTORY_EVENTS)
	assert_lte(behaviour.pending_echo_count(), ChronoFractureBehaviour.MAX_HISTORY_EVENTS)
	assert_lte(behaviour.outputs().size(), ChronoFractureBehaviour.MAX_OUTPUTS)
	assert_lte(behaviour.effective_history_cap(), ChronoFractureBehaviour.MAX_HISTORY_EVENTS)
	var counters := behaviour.counters()
	assert_lte(int(counters["history_size"]), ChronoFractureBehaviour.MAX_HISTORY_EVENTS)
	assert_lte(int(counters["pending_echoes"]), ChronoFractureBehaviour.MAX_HISTORY_EVENTS)
	assert_lte(int(counters["outputs"]), ChronoFractureBehaviour.MAX_OUTPUTS)
	assert_lte(int(counters["pending_stamps"]), 1)
	assert_lte(int(counters["max_history_seen"]), ChronoFractureBehaviour.MAX_HISTORY_EVENTS)
	assert_lte(int(counters["max_outputs_seen"]), ChronoFractureBehaviour.MAX_OUTPUTS)
	var budget_counters := budget.counters()
	assert_lte(int(budget_counters["secondaries"]), budget.max_secondaries)
	assert_lte(int(budget_counters["peak_secondaries"]), budget.max_secondaries)
	assert_lte(int(budget_counters["events_this_tick"]), budget.per_tick_events)
	assert_lte(int(budget_counters["max_depth_seen"]), budget.max_trigger_depth)
	assert_lte(int(budget_counters["history"]), budget.history_limit)


func _vec2(value: Variant) -> Vector2:
	if value is Vector2:
		return value as Vector2
	return Vector2.ZERO
