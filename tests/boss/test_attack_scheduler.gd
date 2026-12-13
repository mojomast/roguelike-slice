extends GutTest


func _attack(id: String, weight: float = 1.0, cooldown_s: float = 0.0,
		windup_s: float = 0.0, min_hp_ratio: float = 0.0,
		max_hp_ratio: float = 1.0) -> Dictionary:
	return {
		"id": id,
		"weight": weight,
		"cooldown_s": cooldown_s,
		"windup_s": windup_s,
		"min_hp_ratio": min_hp_ratio,
		"max_hp_ratio": max_hp_ratio,
	}


func _scheduler(phases: Array, seed_value: int) -> AttackScheduler:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value
	var scheduler := AttackScheduler.new()
	scheduler.setup(phases, rng)
	return scheduler


func _one_phase(attacks: Array) -> Array:
	return [{"id": "opening", "attacks": attacks}]


func test_weighted_choice_avoids_repeats() -> void:
	var scheduler := _scheduler(_one_phase([
		_attack("heavy", 8.0),
		_attack("light", 1.0),
	]), 90210)
	var counts: Dictionary = {"heavy": 0, "light": 0}
	var previous: String = ""
	var repeats: int = 0
	var fires: int = 0
	for i in 240:
		var result: Dictionary = scheduler.tick(0.0, 1.0)
		assert_eq(result["state"], AttackScheduler.STATE_FIRE)
		var id: String = String(result["attack_id"])
		counts[id] = int(counts[id]) + 1
		fires += 1
		if id == previous:
			repeats += 1
		else:
			previous = id
			repeats = 1
		assert_lte(repeats, AttackScheduler.MAX_REPEATS,
				"an eligible alternative breaks a repeat run")
	assert_eq(fires, 240)
	assert_gt(int(counts["light"]), 0, "both weighted attacks can be selected")
	assert_gt(int(counts["heavy"]), int(counts["light"]), "weights bias the draw")


func test_enrage_shortens_cooldowns() -> void:
	var phases: Array = _one_phase([_attack("beam", 1.0, 2.0)])
	var normal := _scheduler(phases, 17)
	var enraged := _scheduler(phases, 17)
	assert_eq(normal.tick(0.0, 1.0)["state"], AttackScheduler.STATE_FIRE)
	assert_eq(enraged.tick(0.0, 1.0)["state"], AttackScheduler.STATE_FIRE)
	var normal_wait: Dictionary = normal.tick(1.0, 1.0)
	var enraged_wait: Dictionary = enraged.tick(1.0, AttackScheduler.ENRAGE_HP_RATIO - 0.01)
	assert_eq(normal_wait["state"], AttackScheduler.STATE_IDLE)
	assert_eq(normal_wait["attack_id"], "")
	assert_eq(enraged_wait["state"], AttackScheduler.STATE_FIRE)
	assert_eq(enraged_wait["attack_id"], "beam")
	assert_eq(normal.tick(1.0, 1.0)["state"], AttackScheduler.STATE_FIRE,
			"the unenraged attack fires after its full cooldown")


func test_phase_change_resets_queue() -> void:
	var scheduler := _scheduler([
		{"id": "opening", "attacks": [_attack("old", 1.0, 0.0, 1.0)]},
		{"id": "second", "attacks": [_attack("new")]},
	], 33)
	var winding_up: Dictionary = scheduler.tick(0.0, 1.0)
	assert_eq(winding_up["state"], AttackScheduler.STATE_WINDUP)
	assert_eq(winding_up["attack_id"], "old")
	scheduler.set_phase("second")
	var after_change: Dictionary = scheduler.tick(0.0, 1.0)
	assert_eq(after_change["state"], AttackScheduler.STATE_FIRE)
	assert_eq(after_change["attack_id"], "new", "the old phase's windup is discarded")
	scheduler.set_phase("opening")
	var reopened: Dictionary = scheduler.tick(0.0, 1.0)
	assert_eq(reopened["state"], AttackScheduler.STATE_WINDUP)
	assert_eq(reopened["attack_id"], "old")


func test_deterministic_for_seed() -> void:
	var phases: Array = _one_phase([
		_attack("fan", 3.0, 0.12, 0.05),
		_attack("ring", 2.0, 0.2, 0.1),
		_attack("dart", 1.0, 0.0, 0.0, 0.0, 0.7),
		_attack("finisher", 4.0, 0.1, 0.0, 0.0, 0.25),
	])
	var first := _scheduler(phases, 123456)
	var second := _scheduler(phases, 123456)
	var first_trace: Array[Dictionary] = []
	var second_trace: Array[Dictionary] = []
	var fires: int = 0
	for i in 160:
		var hp_ratio: float = maxf(0.05, 1.0 - float(i) * 0.01)
		var first_result: Dictionary = first.tick(0.05, hp_ratio)
		first_trace.append(first_result)
		second_trace.append(second.tick(0.05, hp_ratio))
		if first_result["state"] == AttackScheduler.STATE_FIRE:
			fires += 1
	assert_eq(first_trace, second_trace)
	assert_gt(fires, 0, "the compared trace contains attack decisions")
