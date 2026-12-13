extends GutTest
## OBJ-1 contract tests: SideObjectives is a standalone, deterministic state
## machine over caller-owned objective Dictionaries.

const SEED := 424242

const POOL: Array[Dictionary] = [
	{"id": "enemy_kill", "kind": "count", "target": 30, "reward": 80},
	{"id": "medal", "kind": "count", "target": 5, "reward": 40},
	{"id": "flawless", "kind": "no_hit", "target": 1, "reward": 60},
	{"id": "boss_time", "kind": "timer", "target": 90.0, "reward": 100},
	{"id": "no_bomb", "kind": "no_hit", "target": 1, "reward": 25},
	{"id": "graze", "kind": "count", "target": 12, "reward": 35},
]


func test_objectives_drawn_deterministically() -> void:
	var first := SideObjectives.new()
	var second := SideObjectives.new()
	var pool_snapshot: Array = POOL.duplicate(true)

	var first_rng := _rng(SEED)
	var second_rng := _rng(SEED)
	var drawn_a := first.draw(first_rng, POOL, 3)
	var drawn_b := second.draw(second_rng, POOL, 3)

	assert_eq(drawn_a.size(), 3, "draw returns the requested count")
	assert_eq(_ids(drawn_a), _ids(drawn_b), "same seed and pool draw the same ids")
	assert_eq(_unique_count(_ids(drawn_a)), 3, "a draw contains no duplicate ids")
	assert_eq(POOL, pool_snapshot, "draw does not mutate the caller's pool")

	var drawn_ids := _ids(drawn_a)
	for objective: Dictionary in drawn_a:
		assert_true(drawn_ids.has(String(objective["id"])), "each drawn id comes from the pool")
		assert_eq(String(objective["status"]), SideObjectives.STATUS_ACTIVE,
			"drawn objectives start active")


func test_progress_completes_and_pays_once() -> void:
	var pool: Array[Dictionary] = [
		{"id": "enemy_kill", "kind": "count", "target": 3, "reward": 50},
	]
	var side := SideObjectives.new()
	side.draw(_rng(SEED), pool, 1)
	assert_eq(side.active().size(), 1, "the objective is active before any progress")

	side.on_event("enemy_kill")
	side.on_event("enemy_kill")
	assert_true(side.completed().is_empty(), "progress below target does not complete")

	side.on_event("enemy_kill")
	var done := side.completed()
	assert_eq(done.size(), 1, "reaching the target completes the objective")
	assert_eq(int(done[0]["reward"]), 50, "the completed objective keeps its reward")

	assert_eq(side.claim_rewards(), 50, "claim pays the completed reward")
	assert_true(side.completed().is_empty(), "a claimed objective is no longer completed")
	assert_eq(side.claim_rewards(), 0, "claiming twice pays nothing the second time")

	var restored := SideObjectives.new()
	restored.from_dict(side.to_dict())
	assert_eq(restored.claim_rewards(), 0, "the paid state survives serialisation")
	assert_true(restored.completed().is_empty(), "a paid objective stays paid")


func test_failed_objectives_lock() -> void:
	var pool: Array[Dictionary] = [
		{"id": "flawless", "kind": "no_hit", "target": 1, "reward": 40},
	]
	var side := SideObjectives.new()
	side.draw(_rng(SEED), pool, 1)

	side.on_hit_taken()
	assert_true(side.active().is_empty(), "taking a hit fails the no_hit objective")
	assert_true(side.completed().is_empty(), "a failed objective is not completed")

	side.on_event("flawless", 5)
	side.on_hit_taken()
	assert_true(side.active().is_empty(), "a failed objective never reactivates")
	assert_true(side.completed().is_empty(), "events never complete a failed objective")
	assert_eq(side.claim_rewards(), 0, "a failed objective pays nothing")

	var snapshot := side.to_dict()
	var restored := SideObjectives.new()
	restored.from_dict(snapshot)
	var rows: Array = restored.to_dict()["objectives"]
	assert_eq(String(rows[0]["status"]), SideObjectives.STATUS_FAILED,
		"the failed state survives serialisation")
	assert_eq(restored.claim_rewards(), 0, "a restored failure still pays nothing")


func test_timer_objective_expires() -> void:
	var pool: Array[Dictionary] = [
		{"id": "boss_time", "kind": "timer", "target": 90.0, "reward": 25},
	]
	var late := SideObjectives.new()
	late.draw(_rng(SEED), pool, 1)
	late.on_event("boss_time", 1, 91.0)
	assert_true(late.completed().is_empty(), "a timer past its deadline is not completed")
	assert_eq(late.claim_rewards(), 0, "an expired timer pays nothing")

	var expired := SideObjectives.new()
	expired.draw(_rng(SEED), pool, 1)
	expired.on_event("unrelated", 1, 95.0)
	assert_true(expired.completed().is_empty(), "the run clock expires a timer on any event")

	var in_time := SideObjectives.new()
	in_time.draw(_rng(SEED), pool, 1)
	in_time.on_event("boss_time", 1, 50.0)
	assert_eq(in_time.completed().size(), 1, "a timer inside its deadline completes")
	assert_eq(in_time.claim_rewards(), 25, "the completed timer pays its reward")
	assert_eq(in_time.claim_rewards(), 0, "the timer reward is paid only once")


func _rng(seed_value: int) -> RandomNumberGenerator:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value
	return rng


func _ids(objectives: Array) -> Array[String]:
	var out: Array[String] = []
	for objective: Dictionary in objectives:
		out.append(String(objective["id"]))
	return out


func _unique_count(values: Array[String]) -> int:
	var seen: Dictionary = {}
	for value in values:
		seen[value] = true
	return seen.size()
