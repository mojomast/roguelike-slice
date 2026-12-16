extends GutTest
## EVO-WPN-GRAV: Graviton Well base mechanic, evolutions, bounds and snapshots.


func _load_def() -> ArchetypeDef:
	var library := ArchetypeLibrary.load_dir()
	var errors := library.validation_errors()
	assert_eq(errors.size(), 0, "\n".join(errors))
	var def := library.get_def(&"graviton_well")
	assert_not_null(def, "the real Graviton Well definition loads from ArchetypeLibrary")
	return def


func _make_ctx(pos: Vector2, targets: Array, incoming: Array, budget: EffectBudget,
		time_s: float, tick: int, seed_value: int, source_id: int = 7) -> Dictionary:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value
	return {
		"position": pos,
		"aim": Vector2.RIGHT,
		"time": time_s,
		"tick": tick,
		"rng": rng,
		"budget": budget,
		"source_id": source_id,
		"targets": targets,
		"incoming": incoming,
	}


func _target(id: int, pos: Vector2) -> Dictionary:
	return {"id": id, "pos": pos, "hp": 100.0}


func _projectile(id: int, pos: Vector2, interaction: int) -> Dictionary:
	return {"id": id, "pos": pos, "vel": Vector2.ZERO, "interaction": interaction}


func _drain_dicts(budget: EffectBudget) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for event in budget.drain():
		out.append(event.to_dict())
	return out


func _run_scripted(def: ArchetypeDef, evolution: StringName, targets: Array,
		incoming: Array, seed_value: int, charge_stage: int = 0) -> Dictionary:
	var behaviour := GravitonWellBehaviour.new(def)
	if evolution != &"":
		behaviour.set_evolution(evolution)
	var budget := EffectBudget.new()
	var log_outputs: Array[Dictionary] = []
	var log_events: Array[Dictionary] = []
	var dt := 1.0 / 60.0
	for tick in 120:
		budget.begin_tick(tick)
		var ctx := _make_ctx(Vector2(400, 300), targets, incoming, budget, float(tick) * dt, tick, seed_value)
		if tick == 0 and charge_stage > 0:
			behaviour.on_charge_stage(charge_stage, ctx)
		if tick == 0:
			behaviour.on_fire(ctx)
		behaviour.on_tick(dt, ctx)
		for entry in behaviour.outputs():
			log_outputs.append(entry)
		for event_dict in _drain_dicts(budget):
			log_events.append(event_dict)
	return {
		"outputs": log_outputs,
		"events": log_events,
		"counters": behaviour.counters(),
		"snapshot": behaviour.snapshot(),
	}


func _count_kind(outputs: Array[Dictionary], kind: StringName) -> int:
	var count := 0
	for entry in outputs:
		if entry.get("kind", &"") == kind:
			count += 1
	return count


func _total_damage(events: Array[Dictionary], effect_id: StringName) -> float:
	var total := 0.0
	for event in events:
		if StringName(String(event.get("effect_id", ""))) == effect_id:
			total += float(event.get("damage", 0.0))
	return total


func test_base_mechanic_runs_headless_and_is_deterministic() -> void:
	var def := _load_def()
	if def == null:
		return
	var targets: Array = []
	for i in 6:
		targets.append(_target(i + 1, Vector2(470.0 + float(i) * 8.0, 300.0)))
	var incoming: Array = [
		_projectile(101, Vector2(450, 300), ProjectileClass.Kind.REFLECTABLE),
		_projectile(102, Vector2(460, 300), ProjectileClass.Kind.UNREFLECTABLE),
	]
	var first := _run_scripted(def, &"", targets, incoming, 4242)
	var second := _run_scripted(def, &"", targets, incoming, 4242)
	assert_eq(first["outputs"], second["outputs"], "identical outputs for the same seed")
	assert_eq(first["events"], second["events"], "identical effect events for the same seed")
	assert_eq(first["snapshot"], second["snapshot"], "identical final snapshots")

	var outputs: Array[Dictionary] = []
	for entry in first["outputs"] as Array:
		outputs.append(entry as Dictionary)
	assert_gte(_count_kind(outputs, &"well_spawn"), 1, "on_fire creates a well")
	assert_gte(_count_kind(outputs, &"target_nudge"), 1, "the well pulls nearby targets")
	var pulled_projectiles: Dictionary = {}
	for entry in outputs:
		if entry.get("kind", &"") == &"projectile_nudge":
			pulled_projectiles[int(entry.get("id", 0))] = true
	assert_true(pulled_projectiles.has(101), "compatible projectiles are pulled")
	assert_false(pulled_projectiles.has(102), "only compatible projectiles are pulled")
	assert_gte(_count_kind(outputs, &"well_collapse"), 1, "the expired well collapses")

	var pull_ok := true
	var incompatible_pulled := false
	var far_nudge := 0.0
	var near_nudge := 0.0
	for entry in outputs:
		var kind: StringName = entry.get("kind", &"")
		if kind == &"target_nudge":
			var pos: Vector2 = entry.get("pos", Vector2.ZERO)
			var vel: Vector2 = entry.get("vel", Vector2.ZERO)
			if vel.dot((Vector2(400, 300) - pos).normalized()) <= 0.0:
				pull_ok = false
			var target_id: int = int(entry.get("id", 0))
			if target_id == 6:
				far_nudge = vel.length()
			if target_id == 1:
				near_nudge = vel.length()
		elif kind == &"projectile_nudge" and int(entry.get("id", 0)) == 102:
			incompatible_pulled = true
	assert_true(pull_ok, "nudges point toward the anomaly centre")
	assert_false(incompatible_pulled, "unreflectable projectiles ignore the gravity well")
	assert_gt(near_nudge, far_nudge, "pull strength decays with distance")

	var events: Array[Dictionary] = []
	for entry in first["events"] as Array:
		events.append(entry as Dictionary)
	var collapse_damage := _total_damage(events, &"well_collapse")
	assert_gt(collapse_damage, 0.0, "collapse emits attributed damage events")
	var attributed := true
	for entry in events:
		if StringName(String(entry.get("effect_id", ""))) == &"well_collapse":
			if StringName(String(entry.get("archetype_id", ""))) != &"graviton_well":
				attributed = false
			if float(entry.get("damage", 0.0)) <= 0.0:
				attributed = false
	assert_true(attributed, "collapse damage keeps archetype attribution")

	var lone := _run_scripted(def, &"", [_target(1, Vector2(450, 300))], [], 99)
	var lone_events: Array[Dictionary] = []
	for entry in lone["events"] as Array:
		lone_events.append(entry as Dictionary)
	var lone_damage := _total_damage(lone_events, &"well_collapse")
	assert_gt(lone_damage, 0.0)
	assert_gt(collapse_damage, lone_damage * 2.0, "dense targets benefit from collapse")

	var charged := _run_scripted(def, &"", targets, incoming, 4242, 3)
	assert_ne(charged["outputs"], first["outputs"], "charge stages change the well")
	var charged_spawn_radius := 0.0
	for entry in charged["outputs"] as Array:
		var out: Dictionary = entry as Dictionary
		if out.get("kind", &"") == &"well_spawn":
			charged_spawn_radius = float(out.get("radius", 0.0))
	var base_spawn_radius := 0.0
	for entry in outputs:
		if entry.get("kind", &"") == &"well_spawn":
			base_spawn_radius = float(entry.get("radius", 0.0))
	assert_gt(charged_spawn_radius, base_spawn_radius, "charge stages accumulate more nearby energy")


func test_both_evolutions_change_the_outputs() -> void:
	var def := _load_def()
	if def == null:
		return
	var targets: Array = [
		_target(1, Vector2(420, 300)),
		_target(2, Vector2(450, 300)),
		_target(3, Vector2(480, 300)),
		_target(4, Vector2(440, 330)),
	]
	var incoming: Array = [
		_projectile(201, Vector2(430, 300), ProjectileClass.Kind.REFLECTABLE),
		_projectile(202, Vector2(460, 320), ProjectileClass.Kind.ABSORBABLE),
	]
	var base := _run_scripted(def, &"", targets, incoming, 77)
	var base_outputs: Array[Dictionary] = []
	for entry in base["outputs"] as Array:
		base_outputs.append(entry as Dictionary)
	assert_eq(_count_kind(base_outputs, &"orbit_capture"), 0)
	assert_eq(_count_kind(base_outputs, &"shockwave"), 0)

	var peri := _run_scripted(def, &"perihelion_engine", targets, incoming, 77)
	var peri_outputs: Array[Dictionary] = []
	for entry in peri["outputs"] as Array:
		peri_outputs.append(entry as Dictionary)
	assert_ne(peri["outputs"], base["outputs"], "Perihelion Engine changes the outputs")
	assert_gt(_count_kind(peri_outputs, &"orbit_capture"), 0, "Perihelion Engine captures light projectiles")
	assert_gt(_count_kind(peri_outputs, &"orbit_release"), 0, "captured projectiles orbit once then release")
	var peri_events: Array[Dictionary] = []
	for entry in peri["events"] as Array:
		peri_events.append(entry as Dictionary)
	assert_gt(_total_damage(peri_events, &"orbit_release"), 0.0, "orbit release is attributed damage")

	var tidal := _run_scripted(def, &"tidal_cathedral", targets, incoming, 77)
	var tidal_outputs: Array[Dictionary] = []
	for entry in tidal["outputs"] as Array:
		tidal_outputs.append(entry as Dictionary)
	assert_ne(tidal["outputs"], base["outputs"], "Tidal Cathedral changes the outputs")
	var tidal_spawns := 0
	for entry in tidal_outputs:
		if entry.get("kind", &"") == &"well_spawn":
			tidal_spawns += 1
	assert_gt(tidal_spawns, _count_kind(base_outputs, &"well_spawn"), "Tidal Cathedral pairs wells")
	assert_gt(_count_kind(tidal_outputs, &"shockwave"), 0, "Tidal Cathedral ends with one outward shockwave")
	var tidal_collapses := _count_kind(tidal_outputs, &"well_collapse")
	assert_eq(tidal_collapses, 1, "linked wells share one collapse event")
	var tidal_events: Array[Dictionary] = []
	for entry in tidal["events"] as Array:
		tidal_events.append(entry as Dictionary)
	var tidal_damage := _total_damage(tidal_events, &"well_collapse")
	var base_events: Array[Dictionary] = []
	for entry in base["events"] as Array:
		base_events.append(entry as Dictionary)
	var base_damage := _total_damage(base_events, &"well_collapse")
	assert_gt(tidal_damage, base_damage, "Tidal Cathedral collapse scale exceeds base")


func test_bounds_hold_under_a_flood_of_events() -> void:
	var def := _load_def()
	if def == null:
		return
	var behaviour := GravitonWellBehaviour.new(def)
	behaviour.set_evolution(&"perihelion_engine")
	var budget := EffectBudget.new(EffectBudget.MAX_TRIGGER_DEPTH, 12, 8, 24)
	var targets: Array = []
	for i in 300:
		targets.append(_target(i + 1, Vector2(360.0 + float(i % 80), 300.0 + float(i % 37))))
	var incoming: Array = []
	for i in 300:
		incoming.append(_projectile(1000 + i, Vector2(370.0 + float(i % 70), 300.0 + float(i % 53)),
			ProjectileClass.Kind.REFLECTABLE))
	var caps := behaviour.caps()
	var dt := 1.0 / 60.0
	var all_outputs_bounded := true
	for tick in 300:
		budget.begin_tick(tick)
		var ctx := _make_ctx(Vector2(400, 300), targets, incoming, budget, float(tick) * dt, tick, 1234)
		behaviour.on_charge_stage(3, ctx)
		for _fire in 5:
			behaviour.on_fire(ctx)
		behaviour.on_tick(dt, ctx)
		var outputs := behaviour.outputs()
		if outputs.size() > int(caps["max_pending_outputs"]):
			all_outputs_bounded = false
		for entry in outputs:
			for key in ["kind", "pos", "vel", "damage", "ttl"]:
				if not entry.has(key):
					all_outputs_bounded = false
		var counters := behaviour.counters()
		assert_lte(int(counters["active_wells"]), int(caps["max_active_wells"]))
		assert_lte(int(counters["pending_outputs"]), int(caps["max_pending_outputs"]))
		assert_lte(int(counters["orbit_captures"]), int(caps["max_orbit_captures"]))
		assert_lte(int(counters["nudges_last_tick"]), int(caps["max_nudges_per_tick"]))
		assert_lte(int(counters["events_submitted_last_tick"]), int(caps["max_events_per_tick"]))
		assert_lte(int(counters["wells_created_last_fire"]), int(caps["max_wells_per_fire"]))
		assert_lte(int(counters["charge_energy"]), int(caps["max_charge_energy"]))
		assert_lte(int(counters["reserved_secondaries"]), int(caps["max_active_wells"]) + int(caps["max_orbit_captures"]) * int(caps["max_active_wells"]))
		assert_lte(budget.events_this_tick, budget.per_tick_events)
		assert_lte(budget.secondary_count, budget.max_secondaries)
		assert_lte(budget.peak_secondaries, budget.max_secondaries)
		assert_lte(budget.history().size(), budget.history_limit)
		assert_eq(budget.pending_count(), 0, "the behaviour never overflows the budget queue")
		assert_lte(budget.max_depth_seen, budget.max_trigger_depth)
	assert_true(all_outputs_bounded, "every output has the documented fields and bounded queue")


func test_snapshot_round_trips_and_swap_is_clean() -> void:
	var def := _load_def()
	if def == null:
		return
	var targets: Array = [
		_target(1, Vector2(420, 300)),
		_target(2, Vector2(450, 300)),
		_target(3, Vector2(480, 310)),
	]
	var incoming: Array = [
		_projectile(301, Vector2(430, 300), ProjectileClass.Kind.REFLECTABLE),
		_projectile(302, Vector2(460, 300), ProjectileClass.Kind.CANCELLABLE),
	]
	var dt := 1.0 / 60.0
	var original := GravitonWellBehaviour.new(def)
	original.set_evolution(&"perihelion_engine")
	var budget_a := EffectBudget.new()
	for tick in 6:
		budget_a.begin_tick(tick)
		var ctx := _make_ctx(Vector2(400, 300), targets, incoming, budget_a, float(tick) * dt, tick, 555)
		if tick == 0:
			original.on_fire(ctx)
		original.on_tick(dt, ctx)
		budget_a.drain()
	var raw_snapshot := original.snapshot()
	var json_text := JSON.stringify(raw_snapshot)
	var parsed: Variant = JSON.parse_string(json_text)
	assert_true(parsed is Dictionary, "snapshot survives a JSON round-trip")
	var parsed_dict: Dictionary = parsed as Dictionary

	var copy := GravitonWellBehaviour.new(def)
	copy.restore(parsed_dict)
	assert_eq(copy.snapshot(), original.snapshot(), "restored snapshot matches the original")

	var outputs_a: Array[Dictionary] = original.outputs()
	var outputs_b: Array[Dictionary] = copy.outputs()
	assert_eq(outputs_b, outputs_a, "pending outputs round-trip through the snapshot")

	var budget_b := EffectBudget.new()
	for tick in range(6, 90):
		budget_a.begin_tick(tick)
		budget_b.begin_tick(tick)
		var ctx := _make_ctx(Vector2(400, 300), targets, incoming, budget_a, float(tick) * dt, tick, 555)
		var ctx_b := _make_ctx(Vector2(400, 300), targets, incoming, budget_b, float(tick) * dt, tick, 555)
		original.on_tick(dt, ctx)
		copy.on_tick(dt, ctx_b)
		var next_a: Array[Dictionary] = original.outputs()
		var next_b: Array[Dictionary] = copy.outputs()
		assert_eq(next_b, next_a, "restored behaviour reproduces the next outputs at tick %d" % tick)
		budget_a.drain()
		budget_b.drain()

	var swap_behaviour := GravitonWellBehaviour.new(def)
	swap_behaviour.set_evolution(&"perihelion_engine")
	var swap_budget := EffectBudget.new()
	swap_budget.begin_tick(0)
	var swap_ctx := _make_ctx(Vector2(400, 300), targets, incoming, swap_budget, 0.0, 0, 9)
	swap_behaviour.on_fire(swap_ctx)
	swap_behaviour.on_tick(dt, swap_ctx)
	assert_gt(swap_budget.secondary_count, 0, "the live well reserved a secondary")
	swap_behaviour.on_swap(false)
	assert_eq(swap_behaviour.outputs().size(), 0, "swap-out clears pending outputs")
	var clean := swap_behaviour.counters()
	for key in clean.keys():
		assert_eq(int(clean[key]), 0, "swap-out clears %s" % key)
	assert_eq(swap_budget.secondary_count, 0, "swap-out releases all reserved secondaries")
	var clean_snapshot := swap_behaviour.snapshot()
	assert_eq((clean_snapshot["wells"] as Array).size(), 0)
	assert_eq((clean_snapshot["orbits"] as Array).size(), 0)
	assert_eq((clean_snapshot["outbox"] as Array).size(), 0)
	swap_budget.begin_tick(1)
	var later_ctx := _make_ctx(Vector2(400, 300), targets, incoming, swap_budget, dt, 1, 9)
	swap_behaviour.on_tick(dt, later_ctx)
	assert_eq(swap_behaviour.outputs().size(), 0, "no dangling wells tick after swap-out")
	swap_behaviour.on_swap(true)
	swap_budget.begin_tick(2)
	var restart_ctx := _make_ctx(Vector2(400, 300), targets, incoming, swap_budget, dt * 2.0, 2, 9)
	swap_behaviour.on_fire(restart_ctx)
	assert_gt(swap_behaviour.outputs().size(), 0, "swap-in is reusable")
