extends GutTest
## Outcome and measurement-bound policy is independent from the live observer.

const Metrics = preload("res://tools/weapon_identity_baseline_metrics.gd")


func _completed(won: bool = true) -> Dictionary:
	var report := Metrics.new_report(7, 1000)
	report["run_ended"] = true
	report["run_won"] = won
	report["final_lives"] = 2
	report["counts"]["sector_clears"] = 5 if won else 2
	report["counts"]["end_boss_kills"] = 5 if won else 2
	report["counts"]["mid_boss_kills"] = 5 if won else 2
	report["bosses"] = [{"kind": "end", "outcome": "kill", "sector": 5}]
	return report


func test_full_win_requires_final_boss_kill_and_every_sector_clear() -> void:
	var completed := Metrics.classify(_completed())
	assert_eq(completed["status"], Metrics.STATUS_BOSS_KILL)
	assert_true(completed["campaign_complete"])
	assert_true(completed["all_end_bosses_killed"])
	assert_true(completed["all_bosses_killed"])
	var missing_kill := _completed()
	missing_kill["counts"]["end_boss_kills"] = 4
	missing_kill["bosses"] = [{"kind": "end", "outcome": "active", "sector": 5}]
	var invalid := Metrics.classify(missing_kill)
	assert_eq(invalid["status"], Metrics.STATUS_INVALID)
	assert_eq(invalid["invalid_reason"], "won_without_final_boss_kill")


func test_earlier_escape_with_final_kill_is_a_campaign_win_not_all_boss_achievement() -> void:
	var report := _completed()
	report["counts"]["end_boss_kills"] = 4
	report["counts"]["mid_boss_kills"] = 4
	report["counts"]["boss_escapes"] = 1
	report["bosses"] = [
		{"kind": "end", "outcome": "escape", "sector": 2},
		{"kind": "end", "outcome": "kill", "sector": 5},
	]
	var completed := Metrics.classify(report)
	assert_eq(completed["status"], Metrics.STATUS_BOSS_KILL)
	assert_true(completed["campaign_complete"])
	assert_false(completed["all_end_bosses_killed"])
	assert_false(completed["all_bosses_killed"])


func test_final_escape_is_a_loss_and_cannot_be_a_false_win() -> void:
	var escaped := _completed(false)
	escaped["counts"]["sector_clears"] = 4
	escaped["counts"]["end_boss_kills"] = 4
	escaped["counts"]["boss_escapes"] = 1
	escaped["bosses"] = [{"kind": "end", "outcome": "escape", "sector": 5}]
	assert_eq(Metrics.classify(escaped)["status"], Metrics.STATUS_BOSS_ESCAPE)
	var false_win := _completed()
	false_win["counts"]["end_boss_kills"] = 4
	false_win["counts"]["boss_escapes"] = 1
	false_win["bosses"] = [{"kind": "end", "outcome": "escape", "sector": 5}]
	assert_eq(Metrics.classify(false_win)["status"], Metrics.STATUS_INVALID)


func test_player_death_timeout_and_unfinished_run_are_distinct() -> void:
	var died := _completed(false)
	died["final_lives"] = 0
	died["counts"]["player_deaths"] = 3
	assert_eq(Metrics.classify(died)["status"], Metrics.STATUS_PLAYER_DEATH)
	var timed_out := _completed(false)
	timed_out["timed_out"] = true
	assert_eq(Metrics.classify(timed_out)["status"], Metrics.STATUS_TIMEOUT)
	var unfinished := Metrics.new_report(11, 100)
	assert_eq(Metrics.classify(unfinished)["status"], Metrics.STATUS_INVALID)


func test_earlier_escape_does_not_mask_a_later_player_death() -> void:
	var loss := _completed(false)
	loss["final_lives"] = 0
	loss["counts"]["player_deaths"] = 3
	loss["counts"]["boss_escapes"] = 1
	loss["bosses"] = [{"kind": "end", "outcome": "escape", "sector": 2}, {"kind": "end", "outcome": "kill", "sector": 5}]
	assert_eq(Metrics.classify(loss)["status"], Metrics.STATUS_PLAYER_DEATH)


func test_earlier_escape_without_terminal_evidence_is_invalid() -> void:
	var loss := _completed(false)
	loss["counts"]["boss_escapes"] = 1
	loss["bosses"] = [{"kind": "end", "outcome": "escape", "sector": 2}]
	assert_eq(Metrics.classify(loss)["status"], Metrics.STATUS_INVALID)


func test_rail_kills_accumulate_across_two_tunnels() -> void:
	var total := Metrics.empty_rail_damage()
	var first := Metrics.rail_tick({1: 3.0}, {}, 5.0, 1)
	var second := Metrics.rail_tick({2: 4.0}, {}, 7.0, 1)
	total = Metrics.accumulate_rail_tick(total, first)
	total = Metrics.accumulate_rail_tick(total, second)
	assert_eq(total["kills"], 2)
	assert_eq(total["accepted_amount"], 12.0)
	assert_eq(total["incomplete_ticks"], 2)
	assert_eq(total["unresolved_removals"], 2)


func test_rail_lethal_despawn_has_bounds_not_fabricated_overkill() -> void:
	var lethal := Metrics.rail_tick({7: 4.0}, {}, 10.0, 1)
	assert_eq(lethal["effective_hp_lower_bound"], 0.0)
	assert_eq(lethal["effective_hp_upper_bound"], 10.0)
	assert_eq(lethal["overkill_upper_bound"], 10.0)
	assert_eq(lethal["kills"], 1)
	assert_false(lethal["complete"])


func test_rail_noncombat_despawn_does_not_invent_damage_or_overkill() -> void:
	var despawn := Metrics.rail_tick({7: 4.0}, {}, 0.0, 0)
	assert_eq(despawn["effective_hp_lower_bound"], 0.0)
	assert_eq(despawn["effective_hp_upper_bound"], 0.0)
	assert_eq(despawn["overkill_upper_bound"], 0.0)
	assert_eq(despawn["unresolved_removals"], 1)
	assert_false(despawn["complete"])


func test_rail_new_spawn_hit_same_tick_marks_observation_incomplete() -> void:
	var spawned := Metrics.rail_tick({}, {9: 2.0}, 4.0, 0)
	assert_eq(spawned["effective_hp_lower_bound"], 0.0)
	assert_eq(spawned["overkill_upper_bound"], 4.0)
	assert_eq(spawned["untracked_spawns"], 1)
	assert_false(spawned["complete"])


func test_rail_surviving_target_tick_can_be_exact() -> void:
	var tick := Metrics.rail_tick({7: 4.0}, {7: 1.5}, 2.5, 0)
	assert_eq(tick["effective_hp_lower_bound"], 2.5)
	assert_eq(tick["overkill_upper_bound"], 0.0)
	assert_true(tick["complete"])


func test_rail_spawn_and_kill_between_snapshots_remains_incomplete() -> void:
	var tick := Metrics.rail_tick({}, {}, 8.0, 1)
	assert_eq(tick["effective_hp_lower_bound"], 0.0)
	assert_eq(tick["effective_hp_upper_bound"], 8.0)
	assert_eq(tick["overkill_upper_bound"], 8.0)
	assert_eq(tick["kills"], 1)
	assert_false(tick["complete"])
	var unobserved := Metrics.rail_tick({}, {}, 4.0, 0)
	assert_false(unobserved["complete"], "Unaccounted accepted damage cannot be exact")


func test_boss_damage_uses_bound_entity_identity_not_latest_row() -> void:
	var first := {"name": "Core Warden"}
	var second := {"name": "Core Warden"}
	var rows := {101: first, 202: second}
	assert_true(Metrics.attribute_boss_damage(rows, 101, 5.0, 4.0))
	assert_true(Metrics.attribute_boss_damage(rows, 202, 7.0, 2.0))
	assert_true(Metrics.attribute_boss_damage(rows, 101, 2.0, 2.0))
	assert_eq(first["accepted_damage"], 7.0)
	assert_eq(first["effective_damage"], 6.0)
	assert_eq(first["overkill"], 1.0)
	assert_eq(second["accepted_damage"], 7.0)
	assert_eq(second["effective_damage"], 2.0)
	assert_eq(second["overkill"], 5.0)
	assert_false(Metrics.attribute_boss_damage(rows, 999, 100.0, 100.0))


func test_perf_summary_uses_nearest_rank_and_empty_is_explicit() -> void:
	var summary := Metrics.perf_summary([4.0, 1.0, 3.0, 2.0])
	assert_eq(summary["samples"], 4)
	assert_eq(summary["mean_ms"], 2.5)
	assert_eq(summary["p50_ms"], 2.0)
	assert_eq(summary["p95_ms"], 4.0)
	assert_eq(summary["max_ms"], 4.0)
	assert_eq(Metrics.perf_summary([])["samples"], 0)


func test_fingerprint_repeatability_excludes_only_host_timing_and_output() -> void:
	var first := _completed()
	first["performance"] = {"p95_ms": 1.0}
	first["wall_time_ms"] = 10.0
	first["output_path"] = "first.json"
	var second := first.duplicate(true)
	second["performance"] = {"p95_ms": 99.0}
	second["wall_time_ms"] = 20.0
	second["output_path"] = "second.json"
	first["driver_steps_taken"] = 100
	first["sectors"] = [{"start_driver_samples": 0, "end_driver_samples": 90}]
	second["driver_steps_taken"] = 101
	second["sectors"] = [{"start_driver_samples": 1, "end_driver_samples": 91}]
	first["bosses"][0]["entity_instance_id"] = 101
	second["bosses"][0]["entity_instance_id"] = 202
	assert_eq(Metrics.fingerprint(first), Metrics.fingerprint(second))
	second["counts"]["side_reflections"] = 1
	assert_ne(Metrics.fingerprint(first), Metrics.fingerprint(second))
