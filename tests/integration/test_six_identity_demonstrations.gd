extends GutTest


func _play(id: String) -> Dictionary:
	var demo := IdentityDemo.new()
	var errors := demo.start(self, id)
	assert_eq(errors, [] as Array[String], id)
	await get_tree().process_frame
	if errors.is_empty():
		while not demo.done():
			demo.advance()
	var result := demo.report
	print("DEMO ", id, " seed=", result.seed, " effects=", result.effects.keys(),
		" HP loss entries=", result.damage.size(), " rail=", result.rail)
	demo.close()
	assert_false(result.damage.is_empty())
	assert_eq(result.get("refusals", -1), 0)
	for build: Dictionary in result.builds:
		if not build.evolutions.is_empty():
			assert_has(build.selected, &"trigger")
			assert_has(build.selected, &"transformation")
	return result


func _lost(report: Dictionary, target: int, amount: float, at: int = -1) -> bool:
	for hit: Dictionary in report.damage:
		if hit.target == target and (at < 0 or hit.tick == at) and is_equal_approx(hit.hp_loss, amount):
			return true
	return false


func test_demo_mirror_reflection_charge_overdrive() -> void:
	var r := await _play("mirror")
	assert_true(r.perfect)
	assert_gt(r.charge, 0)
	assert_eq(r.od_peak, PewOverdrive.CAP)
	assert_gt(r.od_active, 0)
	assert_eq(r.od_remaining, 0)
	assert_has(r.effects, "mirror_capture")
	assert_has(r.effects, "mirror_counter_volley")
	assert_eq(r.effects.mirror_counter_volley.size(), 1)
	var counter := float(r.effects.mirror_counter_volley[0].submitted)
	assert_gt(counter, 9.0, "The staged capture is stronger than a base perfect parry")
	assert_true(_lost(r, 0, counter * 1.5), "The counter landed with the active Overdrive multiplier")


func test_demo_singularity_gravity_electric_collapse() -> void:
	var r := await _play("singularity")
	assert_has(r.effects, "compression")
	assert_has(r.effects, "well_collapse")
	assert_gt(r.arc_queries, 0, "Arc hit the same target before compression")
	assert_eq(r.charge, 3)
	var compression: Dictionary = r.effects.compression[0]
	assert_gt(compression.energy, 0)
	assert_true(_lost(r, 0, compression.submitted, compression.tick))
	var collapse: Dictionary = r.effects.well_collapse[0]
	assert_true(_lost(r, 0, collapse.submitted, collapse.tick))
	assert_eq(r.swaps, 1)


func test_demo_engineer_constructs_and_prisms() -> void:
	var r := await _play("engineer")
	assert_gt(r.constructs, 0)
	assert_eq(r.prisms, 1)
	assert_has(r.effects, "orbit_strike")
	assert_has(r.effects, "intercept")
	assert_true(_lost(r, 0, 6.0, r.effects.orbit_strike[0].tick))
	assert_has(r.effects, "split_ray")
	assert_eq(r.effects.split_ray.size(), 2)
	for i in 2:
		var ray: Dictionary = r.effects.split_ray[i]
		assert_eq(String(ray.kind), "solar")
		assert_true(_lost(r, i + 1, ray.submitted, ray.tick))
	assert_eq(r.swaps, 1)


func test_demo_ghost_movement_and_echoes() -> void:
	var r := await _play("ghost")
	assert_has(r.effects, "plane")
	assert_has(r.effects, "chrono_echo_spawn")
	assert_true(_lost(r, 1, 12.0), "A telegraphed movement plane struck the crossing target")
	assert_eq(r.echo_kills, 1)
	assert_eq(r.effects.chrono_echo_spawn[0].generation, 1)
	assert_eq(r.effects.chrono_echo_spawn[0].stage, 2)
	assert_true(_lost(r, 0, r.effects.chrono_echo_spawn[1].submitted))
	assert_eq(r.swaps, 1)


func test_demo_infection_biological_cascade() -> void:
	var r := await _play("infection")
	assert_gt(r.marks, 0)
	assert_has(r.effects, "bloom")
	assert_has(r.effects, "nectar")
	assert_eq(r.effects.bloom.size(), 2)
	var deaths: Array = r.damage.filter(func(row: Dictionary) -> bool: return row.remaining == 0.0)
	assert_eq(deaths.size(), 3)
	assert_eq(deaths[0].target, 1)
	for i in [1, 2]:
		assert_gt(int(deaths[i].tick), int(deaths[0].tick))
		assert_eq(deaths[i].tick, r.effects.bloom[0].tick)
	assert_gt(float(r.get("hp_after", 0)), float(r.get("hp_before", 0)))


func test_demo_risk_taker_graze_and_discharge() -> void:
	var r := await _play("risk")
	assert_gte(r.graze_count, 3)
	assert_has(r.effects, "lightning")
	assert_has(r.effects, "shockwave")
	assert_eq(r.effects.lightning.size(), 2)
	assert_eq(r.effects.lightning[0].space, "side")
	assert_eq(r.effects.lightning[1].space, "rail")
	assert_true(_lost(r, 0, 24.0, r.effects.lightning[0].tick))
	assert_true(_lost(r, 1, 8.0, r.effects.shockwave[0].tick))
	assert_eq(r.rail_kills, 1)
	assert_eq(r.rail, "returned")
	assert_gt(r.rail_damage, 0.0)
