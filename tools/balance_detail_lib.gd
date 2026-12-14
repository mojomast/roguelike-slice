class_name BalanceDetailLib
extends RefCounted

const BUCKET_SECONDS := 10.0
const MIN_EMPTY_SECONDS := 4.0
const UNKNOWN_CAUSE := "unknown"
const UNRECORDED_TIME := -1.0
const EPSILON := 0.000001


static func density_buckets(samples: Array) -> Array[Dictionary]:
	var totals: Dictionary = {}
	for sample_value in samples:
		var sample: Dictionary = sample_value
		var time_s := maxf(0.0, float(sample.get("time_s", 0.0)))
		var enemies := maxi(0, int(sample.get("enemies", 0)))
		var index := int(floor(time_s / BUCKET_SECONDS))
		if not totals.has(index):
			totals[index] = {"total": 0, "maximum": 0, "samples": 0}
		var bucket: Dictionary = totals[index]
		bucket["total"] = int(bucket["total"]) + enemies
		bucket["maximum"] = maxi(int(bucket["maximum"]), enemies)
		bucket["samples"] = int(bucket["samples"]) + 1
	var indices: Array[int] = []
	for index_value in totals.keys():
		indices.append(int(index_value))
	indices.sort()
	var out: Array[Dictionary] = []
	for index in indices:
		var bucket: Dictionary = totals[index]
		var count := int(bucket["samples"])
		out.append({
			"bucket": index,
			"start_s": float(index) * BUCKET_SECONDS,
			"end_s": float(index + 1) * BUCKET_SECONDS,
			"mean_enemies": float(int(bucket["total"])) / float(count),
			"max_enemies": int(bucket["maximum"]),
			"samples": count,
		})
	return out


static func empty_stretches(samples: Array, end_s: float = UNRECORDED_TIME,
		minimum_s: float = MIN_EMPTY_SECONDS) -> Array[Dictionary]:
	var ordered: Array = samples.duplicate(true)
	ordered.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		return float(a.get("time_s", 0.0)) < float(b.get("time_s", 0.0)))
	var finish_s := end_s
	if finish_s < 0.0 and not ordered.is_empty():
		finish_s = float(ordered.back().get("time_s", 0.0))
	var out: Array[Dictionary] = []
	var start_s := UNRECORDED_TIME
	for sample_value in ordered:
		var sample: Dictionary = sample_value
		var time_s := float(sample.get("time_s", 0.0))
		var is_empty := int(sample.get("enemies", 0)) == 0 and not bool(sample.get("boss_alive", false))
		if is_empty:
			if start_s < 0.0:
				start_s = time_s
		elif start_s >= 0.0:
			_append_stretch(out, start_s, time_s, minimum_s)
			start_s = UNRECORDED_TIME
	if start_s >= 0.0:
		_append_stretch(out, start_s, finish_s, minimum_s)
	return out


static func _append_stretch(out: Array[Dictionary], start_s: float, end_s: float, minimum_s: float) -> void:
	var length_s := maxf(0.0, end_s - start_s)
	if length_s + EPSILON < minimum_s:
		return
	out.append({"start_s": start_s, "end_s": end_s, "length_s": length_s})


static func group_by_cause(events: Array) -> Dictionary:
	var counts: Dictionary = {}
	for event_value in events:
		var cause := UNKNOWN_CAUSE
		if event_value is Dictionary:
			cause = String(event_value.get("cause", UNKNOWN_CAUSE)).strip_edges()
		elif event_value is String or event_value is StringName:
			cause = String(event_value).strip_edges()
		if cause.is_empty():
			cause = UNKNOWN_CAUSE
		counts[cause] = int(counts.get(cause, 0)) + 1
	return counts


static func summarize_seed(record: Dictionary) -> Dictionary:
	var deaths: Array = record.get("deaths", [])
	var shield_hits: Array = record.get("shield_hits", [])
	var density_samples: Array = record.get("density", [])
	return {
		"kills": int(record.get("kills", 0)),
		"score": int(record.get("score", 0)),
		"lives_lost": deaths.size(),
		"deaths_by_cause": group_by_cause(deaths),
		"shield_hits": shield_hits.size(),
		"shield_hits_by_cause": group_by_cause(shield_hits),
		"density": density_buckets(density_samples),
		"empty_stretches": empty_stretches(density_samples, float(record.get("end_s", UNRECORDED_TIME))),
		"bosses": (record.get("bosses", []) as Array).duplicate(true),
	}


static func summarize_runs(records: Array) -> Dictionary:
	var total_kills := 0
	var total_score := 0
	var lives_lost := 0
	var shield_hits := 0
	var deaths_by_cause: Dictionary = {}
	var shield_hits_by_cause: Dictionary = {}
	var density_samples: Array = []
	var bosses: Array = []
	var empty_stretch_count := 0
	var empty_stretch_seconds := 0.0
	for record_value in records:
		var record: Dictionary = record_value
		var seed_summary := summarize_seed(record)
		total_kills += int(seed_summary["kills"])
		total_score += int(seed_summary["score"])
		lives_lost += int(seed_summary["lives_lost"])
		shield_hits += int(seed_summary["shield_hits"])
		_merge_counts(deaths_by_cause, seed_summary["deaths_by_cause"])
		_merge_counts(shield_hits_by_cause, seed_summary["shield_hits_by_cause"])
		density_samples.append_array(record.get("density", []))
		bosses.append_array(record.get("bosses", []))
		var stretches: Array = seed_summary["empty_stretches"]
		empty_stretch_count += stretches.size()
		for stretch_value in stretches:
			empty_stretch_seconds += float(stretch_value.get("length_s", 0.0))
	var runs := records.size()
	return {
		"runs": runs,
		"total_kills": total_kills,
		"mean_kills": float(total_kills) / float(runs) if runs > 0 else 0.0,
		"total_score": total_score,
		"mean_score": float(total_score) / float(runs) if runs > 0 else 0.0,
		"lives_lost": lives_lost,
		"deaths_by_cause": deaths_by_cause,
		"shield_hits": shield_hits,
		"shield_hits_by_cause": shield_hits_by_cause,
		"density": density_buckets(density_samples),
		"empty_stretch_count": empty_stretch_count,
		"empty_stretch_seconds": empty_stretch_seconds,
		"bosses": _summarize_bosses(bosses),
	}


static func _merge_counts(target: Dictionary, addition: Dictionary) -> void:
	for cause in addition:
		target[cause] = int(target.get(cause, 0)) + int(addition[cause])


static func _summarize_bosses(events: Array) -> Array[Dictionary]:
	var totals: Dictionary = {}
	for event_value in events:
		var event: Dictionary = event_value
		var key := "%s\n%s" % [String(event.get("role", "")), String(event.get("name", ""))]
		if not totals.has(key):
			totals[key] = {"event": event.duplicate(), "spawned": 0, "defeated": 0,
				"spawn_total": 0.0, "defeat_total": 0.0}
		var total: Dictionary = totals[key]
		total["spawned"] = int(total["spawned"]) + 1
		total["spawn_total"] = float(total["spawn_total"]) + float(event.get("spawn_s", 0.0))
		var defeat_s := float(event.get("defeat_s", UNRECORDED_TIME))
		if defeat_s >= 0.0:
			total["defeated"] = int(total["defeated"]) + 1
			total["defeat_total"] = float(total["defeat_total"]) + defeat_s
	var keys: Array = totals.keys()
	keys.sort()
	var out: Array[Dictionary] = []
	for key in keys:
		var total: Dictionary = totals[key]
		var event: Dictionary = total["event"]
		var defeated := int(total["defeated"])
		out.append({
			"name": String(event.get("name", "")),
			"role": String(event.get("role", "")),
			"spawned": int(total["spawned"]),
			"defeated": defeated,
			"mean_spawn_s": float(total["spawn_total"]) / float(maxi(1, int(total["spawned"]))),
			"mean_defeat_s": float(total["defeat_total"]) / float(defeated) if defeated > 0 else UNRECORDED_TIME,
		})
	return out


static func format_seed(record: Dictionary) -> String:
	var summary := summarize_seed(record)
	var lines := PackedStringArray()
	lines.append("### Seed %d detail" % int(record.get("seed", 0)))
	lines.append("")
	lines.append("Kills: %d | Score: %d | Lives lost: %d | Shield hits: %d" % [
		int(summary["kills"]), int(summary["score"]), int(summary["lives_lost"]), int(summary["shield_hits"])])
	lines.append("")
	lines.append_array(_format_counts("Lives lost by cause", summary["deaths_by_cause"]))
	lines.append("")
	lines.append_array(_format_counts("Shield hits by cause", summary["shield_hits_by_cause"]))
	lines.append("")
	lines.append_array(_format_density(summary["density"]))
	lines.append("")
	lines.append("**Empty stretches (>= 4 s, no boss)**")
	var stretches: Array = summary["empty_stretches"]
	if stretches.is_empty():
		lines.append("- None")
	for stretch_value in stretches:
		var stretch: Dictionary = stretch_value
		lines.append("- Start %s s, length %s s" % [
			_num(stretch.get("start_s", 0.0)), _num(stretch.get("length_s", 0.0))])
	lines.append("")
	lines.append_array(_format_seed_bosses(summary["bosses"]))
	return "\n".join(lines)


static func format_summary(records: Array) -> String:
	var summary := summarize_runs(records)
	var lines := PackedStringArray()
	lines.append("### Detail summary")
	lines.append("")
	lines.append("Runs: %d | Total kills: %d | Mean kills: %s | Total score: %d | Mean score: %s" % [
		int(summary["runs"]), int(summary["total_kills"]), _num(summary["mean_kills"]),
		int(summary["total_score"]), _num(summary["mean_score"])])
	lines.append("")
	lines.append_array(_format_counts("Lives lost by cause", summary["deaths_by_cause"]))
	lines.append("")
	lines.append_array(_format_counts("Shield hits by cause", summary["shield_hits_by_cause"]))
	lines.append("")
	lines.append_array(_format_density(summary["density"]))
	lines.append("")
	lines.append("**Empty stretches (>= 4 s, no boss)**")
	lines.append("- Count: %d | Total length: %s s" % [
		int(summary["empty_stretch_count"]), _num(summary["empty_stretch_seconds"])])
	lines.append("")
	lines.append_array(_format_summary_bosses(summary["bosses"]))
	return "\n".join(lines)


static func _format_counts(title: String, counts: Dictionary) -> PackedStringArray:
	var lines := PackedStringArray(["**%s**" % title, "| Cause | Count |", "|---|---:|"])
	if counts.is_empty():
		lines.append("| none | 0 |")
	var causes: Array = counts.keys()
	causes.sort()
	for cause in causes:
		lines.append("| %s | %d |" % [String(cause), int(counts[cause])])
	return lines


static func _format_density(rows: Array) -> PackedStringArray:
	var lines := PackedStringArray(["**Enemy density (live count sampled every 1 s)**",
		"| Level time (s) | Mean | Max |", "|---|---:|---:|"])
	if rows.is_empty():
		lines.append("| none | 0.00 | 0 |")
	for row_value in rows:
		var row: Dictionary = row_value
		lines.append("| %d-%d | %s | %d |" % [int(row.get("start_s", 0.0)), int(row.get("end_s", 0.0)),
			_num(row.get("mean_enemies", 0.0)), int(row.get("max_enemies", 0))])
	return lines


static func _format_seed_bosses(bosses: Array) -> PackedStringArray:
	var lines := PackedStringArray(["**Boss times**", "| Boss | Role | Spawn (s) | Defeat (s) |", "|---|---|---:|---:|"])
	if bosses.is_empty():
		lines.append("| none | - | - | - |")
	for boss_value in bosses:
		var boss: Dictionary = boss_value
		lines.append("| %s | %s | %s | %s |" % [String(boss.get("name", "")), String(boss.get("role", "")),
			_num(boss.get("spawn_s", UNRECORDED_TIME)), _num(boss.get("defeat_s", UNRECORDED_TIME))])
	return lines


static func _format_summary_bosses(bosses: Array) -> PackedStringArray:
	var lines := PackedStringArray(["**Boss times**",
		"| Boss | Role | Mean spawn (s) | Mean defeat (s) | Defeated / spawned |", "|---|---|---:|---:|---:|"])
	if bosses.is_empty():
		lines.append("| none | - | - | - | 0 / 0 |")
	for boss_value in bosses:
		var boss: Dictionary = boss_value
		lines.append("| %s | %s | %s | %s | %d / %d |" % [
			String(boss.get("name", "")), String(boss.get("role", "")), _num(boss.get("mean_spawn_s", UNRECORDED_TIME)),
			_num(boss.get("mean_defeat_s", UNRECORDED_TIME)), int(boss.get("defeated", 0)), int(boss.get("spawned", 0))])
	return lines


static func _num(value: Variant) -> String:
	var number := float(value)
	return "-" if number < 0.0 else String.num(number, 2)
