extends GutTest


func _pool() -> Array[Dictionary]:
	var pool: Array[Dictionary] = [
		{"id": &"dart", "cost": 1.0, "tags": ["swarm"]},
		{"id": &"turret", "cost": 4.0, "tags": ["armor"]},
		{"id": &"sniper", "cost": 6.0, "tags": ["anti_armor"]},
		{"id": &"lancer", "cost": 3.0, "tags": []},
		{"id": &"weaver", "cost": 2.5, "tags": ["flyer"]},
	]
	return pool


func _cost_of(pool: Array[Dictionary], id: StringName) -> float:
	for entry in pool:
		if StringName(entry.get("id", &"")) == id:
			return float(entry.get("cost", 0.0))
	return 0.0


func _total_cost(entries: Array[Dictionary], pool: Array[Dictionary]) -> float:
	var total := 0.0
	for entry in entries:
		total += _cost_of(pool, StringName(entry.get("enemy_id", &"")))
	return total


func test_budget_is_respected() -> void:
	var pool := _pool()
	for wave_index in [0, 1, 3, 7, 12]:
		var entries := WaveComposer.compose(42, wave_index, pool, {})
		assert_gt(entries.size(), 0, "a funded wave places at least one enemy")
		assert_lte(entries.size(), WaveComposer.MAX_PER_WAVE)
		var budget := WaveComposer.budget_for(wave_index)
		assert_lte(_total_cost(entries, pool), budget + 0.001)
		var last_time := -1.0
		for entry in entries:
			assert_true(entry.has("enemy_id"), "entry names an enemy")
			assert_true(entry.has("spawn_time"), "entry has a spawn time")
			assert_true(entry.has("lane"), "entry has a lane")
			assert_true(entry.has("formation"), "entry has a formation")
			var lane := float(entry["lane"])
			assert_true(lane >= 0.0 and lane <= 1.0, "lane stays inside the playfield")
			var spawn_time := float(entry["spawn_time"])
			assert_gte(spawn_time, 0.0)
			assert_gte(spawn_time, last_time, "spawn times are ordered")
			last_time = spawn_time
			var formation := String(entry["formation"])
			assert_true(WaveComposer.FORMATIONS.has(formation))


func test_same_seed_same_waves() -> void:
	var pool := _pool()
	for wave_index in [0, 2, 5]:
		var first := WaveComposer.compose(7, wave_index, pool, {})
		var second := WaveComposer.compose(7, wave_index, pool, {})
		assert_eq(first.size(), second.size())
		for i in first.size():
			assert_eq(first[i], second[i], "same seed and wave index replay identically")


func test_difficulty_scales_with_index() -> void:
	var cheap: Array[Dictionary] = [{"id": &"dart", "cost": 1.0, "tags": []}]
	var early := WaveComposer.compose(11, 0, cheap, {})
	var middle := WaveComposer.compose(11, 2, cheap, {})
	assert_gt(WaveComposer.budget_for(2), WaveComposer.budget_for(0))
	assert_gt(_total_cost(middle, cheap), _total_cost(early, cheap),
		"later waves spend a larger budget")
	assert_gte(middle.size(), early.size())
	assert_lte(_total_cost(middle, cheap), WaveComposer.budget_for(2) + 0.001)


func test_empty_pool_returns_empty() -> void:
	var empty: Array[Dictionary] = []
	var entries := WaveComposer.compose(3, 0, empty, {})
	assert_eq(entries.size(), 0)
	assert_gt(WaveComposer.budget_for(0), 0.0)
