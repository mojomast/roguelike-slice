class_name RunStatsModel
extends RefCounted
## View-model text for the run stats / history screen. Pure formatting and
## row shaping: no Control nodes, no engine state beyond the deterministic
## unix-time date helper. `build_rows` reads the keys `EndScreen` already gets
## from `run_ended`; `history_rows` accepts the plain RunHistory dictionaries
## (score, mode, sector_reached, duration_s, won, at_unix) without importing
## that type.

const SCORE_GROUP := 3
const SECONDS_PER_MINUTE := 60
const SECONDS_PER_HOUR := 3600
const PERCENT_SCALE := 100.0
const HISTORY_LIMIT := 10
const RESULT_WIN := "WIN"
const RESULT_LOSS := "LOSS"

## Fixed display order for the results panel. Each entry names a key that
## `run_ended` stats may carry and how to format it. Missing keys are skipped.
const ROW_ORDER := [
	{"key": "score", "label": "Score", "format": "score"},
	{"key": "sector", "label": "Sector", "format": "sector"},
	{"key": "kills", "label": "Kills", "format": "int"},
	{"key": "max_chain", "label": "Best chain", "format": "int"},
	{"key": "grazes", "label": "Grazes", "format": "int"},
	{"key": "capsules", "label": "Capsules", "format": "int"},
	{"key": "duration_s", "label": "Time", "format": "time"},
	{"key": "seed", "label": "Seed", "format": "int"},
]


## Seconds as "m:ss", or "h:mm:ss" once the run passes an hour.
static func format_time(seconds: float) -> String:
	var total := maxi(0, int(floor(seconds)))
	var secs := total % SECONDS_PER_MINUTE
	var mins := (total / SECONDS_PER_MINUTE) % SECONDS_PER_MINUTE
	var hours := total / SECONDS_PER_HOUR
	if hours > 0:
		return "%d:%02d:%02d" % [hours, mins, secs]
	return "%d:%02d" % [mins, secs]


## Digits grouped in threes with commas, sign preserved.
static func format_score(value: int) -> String:
	var digits := str(absi(value))
	var out := ""
	var count := 0
	for i in range(digits.length() - 1, -1, -1):
		out = digits[i] + out
		count += 1
		if count % SCORE_GROUP == 0 and i > 0:
			out = "," + out
	return ("-" if value < 0 else "") + out


## A fraction (0.42) as a whole-percent string ("42%").
static func format_percent(ratio: float) -> String:
	return "%d%%" % int(round(ratio * PERCENT_SCALE))


## Rows for the stats panel in ROW_ORDER, skipping keys the run didn't report
## and any key named in `exclude` (the rows another block already lists).
static func build_rows(run_stats: Dictionary, exclude: Array = []) -> Array[Dictionary]:
	var rows: Array[Dictionary] = []
	for spec in ROW_ORDER:
		var key := String(spec.get("key", ""))
		if key.is_empty() or not run_stats.has(key) or exclude.has(key):
			continue
		var label := String(spec.get("label", ""))
		var fmt := String(spec.get("format", "text"))
		rows.append({"key": key, "label": label, "value": _format_value(fmt, run_stats, key)})
	return rows


## History rows newest first, capped at `limit`. Records are plain
## Dictionaries; unusable/missing fields fall back to safe defaults.
static func history_rows(records: Array, limit: int = HISTORY_LIMIT) -> Array:
	var sorted := records.duplicate()
	sorted.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		return int(a.get("at_unix", 0)) > int(b.get("at_unix", 0)))
	var rows: Array[Dictionary] = []
	var count := mini(maxi(limit, 0), sorted.size())
	for i in count:
		var record: Dictionary = sorted[i]
		rows.append({
			"title": _record_title(record),
			"score": format_score(int(record.get("score", 0))),
			"result": RESULT_WIN if bool(record.get("won", false)) else RESULT_LOSS,
			"when": _when_text(record),
		})
	return rows


static func _format_value(fmt: String, run_stats: Dictionary, key: String) -> String:
	var raw: Variant = run_stats[key]
	match fmt:
		"score":
			return format_score(int(raw))
		"time":
			return format_time(float(raw))
		"percent":
			return format_percent(float(raw))
		"sector":
			var here := int(raw)
			if run_stats.has("total_sectors"):
				return "%d / %d" % [here, int(run_stats["total_sectors"])]
			return str(here)
		_:
			return str(raw)


static func _record_title(record: Dictionary) -> String:
	var parts: Array[String] = []
	var mode := _mode_label(String(record.get("mode", "")))
	if not mode.is_empty():
		parts.append(mode)
	if record.has("sector_reached"):
		parts.append("Sector %d" % int(record["sector_reached"]))
	return " - ".join(parts) if not parts.is_empty() else "Run"


## "pressure_2" -> "Pressure 2", "normal" -> "Normal", "daily" -> "Daily".
static func _mode_label(mode: String) -> String:
	var words: Array[String] = []
	for word in mode.split("_"):
		if word.is_empty():
			continue
		words.append(word.substr(0, 1).to_upper() + word.substr(1))
	return " ".join(words)


static func _when_text(record: Dictionary) -> String:
	if not record.has("at_unix"):
		return ""
	var at := int(record["at_unix"])
	if at <= 0:
		return ""
	return Time.get_date_string_from_unix_time(at)
