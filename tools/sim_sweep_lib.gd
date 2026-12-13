extends RefCounted
## Argument parsing and Markdown formatting for tools/sim_sweep.gd. Pure
## helpers with no scene tree so tests can exercise them without running a sim.

const DEFAULT_LEVELS: Array[int] = [1, 2, 3, 4, 5]
const DEFAULT_SEEDS := 8
const KNOWN_LEVELS: Array[int] = [1, 2, 3, 4, 5]

const ROW_HEADER := "| Level | Seed | Won | Ticks | Kills | Lives Left |"
const ROW_DIVIDER := "|---:|---:|---|---:|---:|---:|"
const SUMMARY_HEADER := "| Level | Clears | Mean Lives Left | Mean Ticks |"
const SUMMARY_DIVIDER := "|---:|---:|---:|---:|"
const SUMMARY_TITLE := "Per-level summary"


static func parse_args(args: PackedStringArray) -> Dictionary:
	var levels: Array[int] = DEFAULT_LEVELS.duplicate()
	var seed_count := DEFAULT_SEEDS
	for arg in args:
		if arg.begins_with("--levels="):
			var parsed_levels := _parse_levels(arg.trim_prefix("--levels="))
			var levels_error := String(parsed_levels.get("error", ""))
			if not levels_error.is_empty():
				return _args_error(levels_error)
			levels = parsed_levels.get("levels", []) as Array[int]
		elif arg.begins_with("--seeds="):
			var parsed_seeds := _parse_seed_count(arg.trim_prefix("--seeds="))
			var seeds_error := String(parsed_seeds.get("error", ""))
			if not seeds_error.is_empty():
				return _args_error(seeds_error)
			seed_count = int(parsed_seeds.get("seeds", 0))
		else:
			return _args_error("unknown argument: %s" % arg)
	return {"levels": levels, "seeds": seed_count, "error": ""}


static func _parse_levels(raw: String) -> Dictionary:
	var value := raw.strip_edges()
	if value.is_empty():
		return {"levels": [] as Array[int], "error": "missing --levels"}
	var levels: Array[int] = []
	for part in value.split(","):
		var token := part.strip_edges()
		if not token.is_valid_int():
			return {"levels": [] as Array[int], "error": "invalid level: %s" % token}
		var level_number := token.to_int()
		if not KNOWN_LEVELS.has(level_number):
			return {"levels": [] as Array[int], "error": "unknown level: %d" % level_number}
		levels.append(level_number)
	return {"levels": levels, "error": ""}


static func _parse_seed_count(raw: String) -> Dictionary:
	var value := raw.strip_edges()
	if not value.is_valid_int():
		return {"seeds": 0, "error": "invalid seed count: %s" % value}
	var count := value.to_int()
	if count < 0:
		return {"seeds": 0, "error": "seed count must be 0 or more: %d" % count}
	return {"seeds": count, "error": ""}


static func _args_error(message: String) -> Dictionary:
	return {
		"levels": DEFAULT_LEVELS.duplicate() as Array[int],
		"seeds": DEFAULT_SEEDS,
		"error": message,
	}


static func format_rows(rows: Array) -> String:
	var lines := PackedStringArray()
	lines.append(ROW_HEADER)
	lines.append(ROW_DIVIDER)
	for row_value in rows:
		var row: Dictionary = row_value
		lines.append("| %d | %d | %s | %d | %d | %d |" % [
			int(row.get("level", 0)),
			int(row.get("seed", 0)),
			str(bool(row.get("won", false))),
			int(row.get("ticks", 0)),
			int(row.get("kills", 0)),
			int(row.get("lives_left", 0)),
		])
	lines.append("")
	lines.append(SUMMARY_TITLE)
	lines.append(SUMMARY_HEADER)
	lines.append(SUMMARY_DIVIDER)
	for summary_value in summarize_levels(rows):
		var summary: Dictionary = summary_value
		lines.append("| %d | %d | %.2f | %.2f |" % [
			int(summary.get("level", 0)),
			int(summary.get("clears", 0)),
			float(summary.get("mean_lives_left", 0.0)),
			float(summary.get("mean_ticks", 0.0)),
		])
	return "\n".join(lines)


static func summarize_levels(rows: Array) -> Array[Dictionary]:
	var totals: Dictionary = {}
	for row_value in rows:
		var row: Dictionary = row_value
		var level := int(row.get("level", 0))
		if not totals.has(level):
			totals[level] = {"runs": 0, "wins": 0, "lives_left": 0, "ticks": 0}
		var entry: Dictionary = totals[level]
		entry["runs"] = int(entry.get("runs", 0)) + 1
		entry["wins"] = int(entry.get("wins", 0)) + (1 if bool(row.get("won", false)) else 0)
		entry["lives_left"] = int(entry.get("lives_left", 0)) + int(row.get("lives_left", 0))
		entry["ticks"] = int(entry.get("ticks", 0)) + int(row.get("ticks", 0))
	var level_numbers: Array[int] = []
	for level_value in totals.keys():
		level_numbers.append(int(level_value))
	level_numbers.sort()
	var summaries: Array[Dictionary] = []
	for level in level_numbers:
		var entry: Dictionary = totals[level]
		var runs := int(entry.get("runs", 0))
		summaries.append({
			"level": level,
			"runs": runs,
			"clears": int(entry.get("wins", 0)),
			"mean_lives_left": float(int(entry.get("lives_left", 0))) / float(runs) if runs > 0 else 0.0,
			"mean_ticks": float(int(entry.get("ticks", 0))) / float(runs) if runs > 0 else 0.0,
		})
	return summaries
