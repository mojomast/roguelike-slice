extends RefCounted
## Pure result policy and summarisation for the production campaign observer.

const STATUS_BOSS_KILL := "boss_kill"
const STATUS_BOSS_ESCAPE := "boss_escape"
const STATUS_PLAYER_DEATH := "player_death"
const STATUS_TIMEOUT := "timeout"
const STATUS_INVALID := "invalid"
const REQUIRED_SECTORS := 5


static func new_report(run_seed: int, max_steps: int) -> Dictionary:
	return {
		"schema": "weapon_identity_baseline/v2",
		"seed": run_seed,
		"max_driver_steps": max_steps,
		"status": STATUS_INVALID,
		"invalid_reason": "run_did_not_end",
		"campaign_complete": false,
		"all_end_bosses_killed": false,
		"all_bosses_killed": false,
		"config": {},
		"counts": {
			"sector_clears": 0, "end_boss_kills": 0, "mid_boss_kills": 0,
			"boss_escapes": 0, "player_deaths": 0, "side_charge_volleys": 0,
			"side_charge_bullets": 0, "side_reflections": 0, "side_perfect_reflections": 0,
			"rail_charge_rewards": 0, "rail_reflections": 0, "actual_swaps": 0,
			"swap_requests": 0, "overdrive_activations": 0, "overdrive_finishes": 0,
			"typing_segments": 0, "typing_words": 0, "typing_letters": 0,
			"typing_mistakes": 0, "tunnel_entries": 0, "tunnel_returns": 0,
			"power_activations": 0, "shop_purchases": 0,
		},
		"damage": {
			"side": {"accepted_amount": 0.0, "effective_hp": 0.0, "overkill": 0.0, "hits": 0},
			"rail": empty_rail_damage(),
			"scope": "Observed Health.damaged and CampaignFlight accepted damage; no weapon attribution",
			"boss_component_policy": "all descendant Health components attribute to their root boss entity row",
		},
		"sectors": [], "bosses": [], "tunnels": [], "typing": [],
		"drafts": [], "routes": [], "power_choices": [], "purchases": [],
		"overdrive_finales": [], "difficulty": {}, "economy": {},
		"performance": {}, "run_ended": false, "run_won": false,
		"end_stats": {}, "timed_out": false,
	}


static func classify(report: Dictionary) -> Dictionary:
	var out := report.duplicate(true)
	var counts: Dictionary = out.get("counts", {})
	if bool(out.get("timed_out", false)):
		return _status(out, STATUS_TIMEOUT, "driver_step_cap")
	if not bool(out.get("run_ended", false)):
		return _status(out, STATUS_INVALID, "run_did_not_end")
	var final_boss := latest_end_boss(out)
	if bool(out.get("run_won", false)):
		if int(counts.get("sector_clears", 0)) != REQUIRED_SECTORS:
			return _status(out, STATUS_INVALID, "won_without_five_sector_clears")
		if int(final_boss.get("sector", -1)) != REQUIRED_SECTORS \
				or String(final_boss.get("outcome", "")) != "kill":
			return _status(out, STATUS_INVALID, "won_without_final_boss_kill")
		return _status(out, STATUS_BOSS_KILL, "")
	if int(out.get("final_lives", -1)) == 0 and int(counts.get("player_deaths", 0)) > 0:
		return _status(out, STATUS_PLAYER_DEATH, "no_lives_remaining")
	if int(final_boss.get("sector", -1)) == REQUIRED_SECTORS \
			and String(final_boss.get("outcome", "")) == "escape":
		return _status(out, STATUS_BOSS_ESCAPE, "run_ended_loss_after_terminal_boss_escape")
	return _status(out, STATUS_INVALID, "loss_without_death_or_terminal_escape_evidence")


static func latest_end_boss(report: Dictionary) -> Dictionary:
	var bosses: Array = report.get("bosses", [])
	for index in range(bosses.size() - 1, -1, -1):
		var row: Dictionary = bosses[index]
		if String(row.get("kind", "")) == "end":
			return row
	return {}


static func _status(report: Dictionary, value: String, reason: String) -> Dictionary:
	var counts: Dictionary = report.get("counts", {})
	var end_kills := int(counts.get("end_boss_kills", 0))
	var mid_kills := int(counts.get("mid_boss_kills", 0))
	report["status"] = value
	report["invalid_reason"] = reason
	report["campaign_complete"] = value == STATUS_BOSS_KILL
	report["all_end_bosses_killed"] = end_kills == REQUIRED_SECTORS
	report["all_bosses_killed"] = end_kills == REQUIRED_SECTORS \
		and mid_kills == REQUIRED_SECTORS and int(counts.get("boss_escapes", 0)) == 0
	return report


static func empty_rail_damage() -> Dictionary:
	return {
		"accepted_amount": 0.0,
		"effective_hp_lower_bound": 0.0,
		"effective_hp_upper_bound": 0.0,
		"overkill_upper_bound": 0.0,
		"kills": 0, "complete": true, "incomplete_ticks": 0,
		"unresolved_removals": 0, "untracked_spawns": 0,
	}


static func rail_tick(before_hp: Dictionary, after_hp: Dictionary, accepted: float, kill_delta: int) -> Dictionary:
	var effective := 0.0
	var removals := 0
	var spawns := 0
	for id: Variant in before_hp:
		if after_hp.has(id):
			effective += maxf(0.0, float(before_hp[id]) - float(after_hp[id]))
		else:
			removals += 1
	for id: Variant in after_hp:
		if not before_hp.has(id):
			spawns += 1
	return {
		"accepted_amount": maxf(0.0, accepted),
		"effective_hp_lower_bound": effective,
		"effective_hp_upper_bound": maxf(0.0, accepted),
		"overkill_upper_bound": maxf(0.0, accepted - effective),
		"kills": maxi(0, kill_delta),
		# A spawn and lethal hit can both occur between the endpoint snapshots.
		"complete": removals == 0 and spawns == 0 and kill_delta == 0 \
			and is_equal_approx(effective, maxf(0.0, accepted)),
		"unresolved_removals": removals,
		"untracked_spawns": spawns,
	}


static func accumulate_rail_tick(total: Dictionary, tick: Dictionary) -> Dictionary:
	var out := total.duplicate(true)
	for key: String in ["accepted_amount", "effective_hp_lower_bound", "effective_hp_upper_bound", "overkill_upper_bound"]:
		out[key] = float(out.get(key, 0.0)) + float(tick.get(key, 0.0))
	for key: String in ["kills", "unresolved_removals", "untracked_spawns"]:
		out[key] = int(out.get(key, 0)) + int(tick.get(key, 0))
	out["complete"] = bool(out.get("complete", true)) and bool(tick.get("complete", false))
	out["incomplete_ticks"] = int(out.get("incomplete_ticks", 0)) + (0 if bool(tick.get("complete", false)) else 1)
	return out


static func attribute_boss_damage(rows: Dictionary, entity_id: int, accepted: float, effective: float) -> bool:
	if not rows.has(entity_id):
		return false
	var row: Dictionary = rows[entity_id]
	row["accepted_damage"] = float(row.get("accepted_damage", 0.0)) + accepted
	row["effective_damage"] = float(row.get("effective_damage", 0.0)) + effective
	row["overkill"] = float(row.get("overkill", 0.0)) + maxf(0.0, accepted - effective)
	return true


static func perf_summary(samples_ms: Array) -> Dictionary:
	if samples_ms.is_empty():
		return {"samples": 0, "mean_ms": 0.0, "p50_ms": 0.0, "p95_ms": 0.0, "max_ms": 0.0}
	var ordered: Array = samples_ms.duplicate()
	ordered.sort()
	var total := 0.0
	for value: float in ordered:
		total += value
	return {
		"samples": ordered.size(), "mean_ms": total / ordered.size(),
		"p50_ms": _percentile(ordered, 50.0), "p95_ms": _percentile(ordered, 95.0),
		"max_ms": float(ordered.back()),
	}


static func _percentile(ordered: Array, percentile: float) -> float:
	var rank := int(ceil(percentile * 0.01 * ordered.size())) - 1
	return float(ordered[clampi(rank, 0, ordered.size() - 1)])


static func fingerprint(report: Dictionary) -> Dictionary:
	# Performance and host wall time are not gameplay determinism evidence.
	var out := report.duplicate(true)
	out.erase("performance")
	out.erase("wall_time_ms")
	out.erase("output_path")
	out.erase("driver_steps_taken")
	for sector: Dictionary in out.get("sectors", []):
		sector.erase("start_driver_samples")
		sector.erase("end_driver_samples")
	for boss: Dictionary in out.get("bosses", []):
		boss.erase("entity_instance_id")
	return out


static func ids(resources: Array) -> Array[String]:
	var out: Array[String] = []
	for resource: Variant in resources:
		if resource != null:
			out.append(String(resource.get("id")))
	return out
