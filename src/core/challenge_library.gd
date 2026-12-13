class_name ChallengeLibrary
extends RefCounted
## Weekly challenge roster. The whole roster is the data table below; there is
## one challenge per ISO week, picked deterministically from the date alone so
## every player sees the same challenge in the same week. Pure static helpers,
## no Node tree, no clock and no RNG state: callers pass the date and stats.

## FNV-1a constants copied from RunOptions (same stable hash style as
## daily_seed). RunOptions is a frozen shared contract, so nothing is imported
## from it here.
const FNV_OFFSET := 0x811C9DC5
const FNV_PRIME := 0x01000193
const WEEK_SALT := "spp2-challenge:"

## The roster. Keep this between 8 and 12 entries; ids are stable and kebab-free
## snake_case like every other data id. Every modifier id must exist under
## res://data/modifiers/ (test_modifier_ids_exist loads each one).
const TABLE: Array[Dictionary] = [
	{
		"id": &"first_contact",
		"title": "First Contact",
		"description": "Reach sector 2 while Anemia thins the capsule drops.",
		"modifier_ids": ["anemia"],
		"pressure": 0,
		"goal": {"kind": "reach_sector", "value": 2},
		"reward_text": "Badge: First Contact",
	},
	{
		"id": &"iron_will",
		"title": "Iron Will",
		"description": "Clear all three sectors without losing a single ship.",
		"modifier_ids": ["thick_blood"],
		"pressure": 1,
		"goal": {"kind": "no_lives_lost", "value": 0},
		"reward_text": "Badge: Iron Will",
	},
	{
		"id": &"high_roller",
		"title": "High Roller",
		"description": "Bank 25,000 points with Gold Rush paying out.",
		"modifier_ids": ["gold_rush"],
		"pressure": 0,
		"goal": {"kind": "score_at_least", "value": 25000},
		"reward_text": "Badge: High Roller",
	},
	{
		"id": &"clean_sweep",
		"title": "Clean Sweep",
		"description": "Win the run without buying a single option.",
		"modifier_ids": ["bulkhead"],
		"pressure": 2,
		"goal": {"kind": "win_without_option", "value": 0},
		"reward_text": "Badge: Clean Sweep",
	},
	{
		"id": &"glass_route",
		"title": "Glass Route",
		"description": "Reach sector 3 flying the Glass Cannon build.",
		"modifier_ids": ["glass_cannon"],
		"pressure": 1,
		"goal": {"kind": "reach_sector", "value": 3},
		"reward_text": "Badge: Glass Route",
	},
	{
		"id": &"bullet_dodger",
		"title": "Bullet Dodger",
		"description": "Finish without losing a life under Bullet Storm and Hazard Lights.",
		"modifier_ids": ["bullet_storm", "hazard_lights"],
		"pressure": 2,
		"goal": {"kind": "no_lives_lost", "value": 0},
		"reward_text": "Badge: Bullet Dodger",
	},
	{
		"id": &"hive_breaker",
		"title": "Hive Breaker",
		"description": "Score 40,000 points while the Hive Mind swarms.",
		"modifier_ids": ["hive_mind"],
		"pressure": 3,
		"goal": {"kind": "score_at_least", "value": 40000},
		"reward_text": "Badge: Hive Breaker",
	},
	{
		"id": &"marathon",
		"title": "Marathon",
		"description": "Reach sector 3 while Marrow Drain and Overtime grind you down.",
		"modifier_ids": ["marrow_drain", "overtime"],
		"pressure": 2,
		"goal": {"kind": "reach_sector", "value": 3},
		"reward_text": "Badge: Marathon",
	},
	{
		"id": &"untouchable",
		"title": "Untouchable",
		"description": "Win in Heavy Armor without taking an option.",
		"modifier_ids": ["heavy_armor"],
		"pressure": 3,
		"goal": {"kind": "win_without_option", "value": 0},
		"reward_text": "Badge: Untouchable",
	},
	{
		"id": &"storm_runner",
		"title": "Storm Runner",
		"description": "Score 60,000 points through Plasma Flood and Rivet Storm.",
		"modifier_ids": ["plasma_flood", "rivet_storm"],
		"pressure": 4,
		"goal": {"kind": "score_at_least", "value": 60000},
		"reward_text": "Badge: Storm Runner",
	},
]


## The whole roster, in table order. Fresh ChallengeDef instances every call so
## a UI can edit one without touching the shared table.
static func all() -> Array[ChallengeDef]:
	var out: Array[ChallengeDef] = []
	for row: Dictionary in TABLE:
		out.append(_make(row))
	return out


## The challenge for a date written as YYYYMMDD. Dates in the same ISO week
## always map to the same challenge; each new ISO week advances the index, so a
## week boundary always changes the pick (the roster has more than one entry).
static func for_date(yyyymmdd: int) -> ChallengeDef:
	var defs := all()
	if defs.is_empty():
		return null
	var info := _week_info(yyyymmdd)
	var iso_year := int(info["year"])
	var serial := int(info["serial"])
	# Hash the year's first ISO-week key for a stable per-year offset, then walk
	# the roster one step per week. Same hash style as RunOptions.daily_seed.
	var offset := _fnv1a(WEEK_SALT + "%04d-W01" % iso_year) % defs.size()
	var index := posmod(serial + offset, defs.size())
	return defs[index]


## Goal progress for a finished (or in-progress) run. Returns
## {"done": bool, "progress": float in 0..1}. Recognised run_stats keys:
##   reach_sector         reached_sector (or sector)
##   no_lives_lost        lives_lost (or deaths)
##   score_at_least       score
##   win_without_option   won (or victory), options_used (or options)
static func evaluate(def: ChallengeDef, run_stats: Dictionary) -> Dictionary:
	if def == null or not def.is_valid_goal():
		return {"done": false, "progress": 0.0}
	var target := def.goal_value()
	match def.goal_kind():
		ChallengeDef.GOAL_REACH_SECTOR:
			var reached := _stat_int(run_stats, ["reached_sector", "sector"], 0)
			var reach_progress := 1.0 if target <= 0 else clampf(float(reached) / float(target), 0.0, 1.0)
			return {"done": reached >= target, "progress": reach_progress}
		ChallengeDef.GOAL_NO_LIVES_LOST:
			var lost := _stat_int(run_stats, ["lives_lost", "deaths"], 0)
			if lost <= target:
				return {"done": true, "progress": 1.0}
			return {"done": false, "progress": clampf(float(target + 1) / float(lost + 1), 0.0, 1.0)}
		ChallengeDef.GOAL_SCORE_AT_LEAST:
			var score := _stat_int(run_stats, ["score"], 0)
			var score_progress := 1.0 if target <= 0 else clampf(float(score) / float(target), 0.0, 1.0)
			return {"done": score >= target, "progress": score_progress}
		ChallengeDef.GOAL_WIN_WITHOUT_OPTION:
			var won := _stat_bool(run_stats, ["won", "victory"], false)
			var options := _stat_int(run_stats, ["options_used", "options"], 0)
			if not won:
				return {"done": false, "progress": 0.0}
			if options <= target:
				return {"done": true, "progress": 1.0}
			return {"done": false, "progress": clampf(1.0 / float(options - target + 1), 0.0, 1.0)}
	return {"done": false, "progress": 0.0}


static func _make(row: Dictionary) -> ChallengeDef:
	var def := ChallengeDef.new()
	def.id = StringName(row.get("id", ""))
	def.title = String(row.get("title", ""))
	def.description = String(row.get("description", ""))
	var mods: Array[String] = []
	var rows: Variant = row.get("modifier_ids", [])
	if rows is Array:
		for raw: Variant in (rows as Array):
			mods.append(String(raw))
	def.modifier_ids = mods
	def.pressure = int(row.get("pressure", 0))
	var goal_raw: Variant = row.get("goal", {})
	if goal_raw is Dictionary:
		def.goal = (goal_raw as Dictionary).duplicate(true)
	def.reward_text = String(row.get("reward_text", ""))
	return def


static func _stat_int(stats: Dictionary, keys: Array, fallback: int) -> int:
	for key: String in keys:
		if stats.has(key):
			return int(stats[key])
	return fallback


static func _stat_bool(stats: Dictionary, keys: Array, fallback: bool) -> bool:
	for key: String in keys:
		if stats.has(key):
			return bool(stats[key])
	return fallback


## 32-bit FNV-1a over UTF-8 bytes, copied from RunOptions.fnv1a.
static func _fnv1a(text: String) -> int:
	var h := FNV_OFFSET
	for byte: int in text.to_utf8_buffer():
		h = ((h ^ byte) * FNV_PRIME) & 0xFFFFFFFF
	return h


## ISO week year, week number and a global week ordinal (counted from the
## Thursday that defines the week, so it advances by exactly one per boundary).
static func _week_info(yyyymmdd: int) -> Dictionary:
	var year := yyyymmdd / 10000
	var month := (yyyymmdd / 100) % 100
	var day := yyyymmdd % 100
	var days := _days_from_civil(year, month, day)
	var weekday := posmod(days + 3, 7) + 1
	var thursday := days + (4 - weekday)
	var iso_year := int(_civil_from_days(thursday)["year"])
	var week := (thursday - _days_from_civil(iso_year, 1, 1)) / 7 + 1
	return {"year": iso_year, "week": week, "serial": _floor_div(thursday, 7)}


## Days since 1970-01-01 from a proleptic Gregorian date (Howard Hinnant).
static func _days_from_civil(year: int, month: int, day: int) -> int:
	var y := year
	if month <= 2:
		y -= 1
	var era := y
	if y < 0:
		era = y - 399
	era = era / 400
	var yoe := y - era * 400
	var mp := month + 9
	if month > 2:
		mp = month - 3
	var doy := (153 * mp + 2) / 5 + day - 1
	var doe := yoe * 365 + yoe / 4 - yoe / 100 + doy
	return era * 146097 + doe - 719468


## Proleptic Gregorian date from days since 1970-01-01 (Howard Hinnant).
static func _civil_from_days(days: int) -> Dictionary:
	var z := days + 719468
	var era := z
	if z < 0:
		era = z - 146096
	era = era / 146097
	var doe := z - era * 146097
	var yoe := (doe - doe / 1460 + doe / 36524 - doe / 146096) / 365
	var y := yoe + era * 400
	var doy := doe - (365 * yoe + yoe / 4 - yoe / 100)
	var mp := (5 * doy + 2) / 153
	var d := doy - (153 * mp + 2) / 5 + 1
	var m := mp + 3
	if mp >= 10:
		m = mp - 9
	if m <= 2:
		y += 1
	return {"year": y, "month": m, "day": d}


static func _floor_div(a: int, b: int) -> int:
	var q := a / b
	if a % b != 0 and (a < 0) != (b < 0):
		q -= 1
	return q
