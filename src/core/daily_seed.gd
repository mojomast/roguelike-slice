class_name DailySeed
extends RefCounted
## Date-derived run seeds for the shared Daily Run and its weekly variant.
## Pure and standalone: callers pass the calendar date, so nothing here ever
## reads the clock. Uses a hand-rolled FNV-1a 64 hash because String.hash() is
## not guaranteed stable across engine versions or platforms.

## Bumped only if the seed recipe itself must change.
const DEFAULT_SALT := "spp2-daily-v1"
const DAILY_PREFIX := "daily"
const WEEKLY_PREFIX := "weekly"
## FNV-1a 64-bit parameters. The offset basis does not fit a positive GDScript
## int literal, so it is written as the equivalent negative two's-complement
## value; multiplication wraps at 64 bits, which is what FNV wants.
const FNV_OFFSET_64 := -3750763034362895579
const FNV_PRIME_64 := 1099511628211
## Every public seed stays inside 31 bits so it is always a positive int.
const SEED_MASK := 0x7FFFFFFF


## Daily seed for one calendar date (UTC date components, no time of day).
static func seed_for_date(year: int, month: int, day: int, salt: String = DEFAULT_SALT) -> int:
	return _hashed_seed("%s|%s|%04d-%02d-%02d" % [DAILY_PREFIX, salt, year, month, day])


## ISO-8601 week key such as "2026-W50". ISO weeks belong to the year that owns
## their Thursday, so a late-December date can report the next year's week 1.
static func week_key(year: int, month: int, day: int) -> String:
	var days := _days_from_civil(year, month, day)
	var weekday := _iso_weekday(days)
	var day_of_year := days - _days_from_civil(year, 1, 1) + 1
	var week := (day_of_year - weekday + 10) / 7
	var iso_year := year
	if week < 1:
		iso_year = year - 1
		week = _weeks_in_year(iso_year)
	elif week > _weeks_in_year(year):
		iso_year = year + 1
		week = 1
	return "%04d-W%02d" % [iso_year, week]


## One seed shared by every day of the date's ISO week.
static func seed_for_week(year: int, month: int, day: int, salt: String = DEFAULT_SALT) -> int:
	return _hashed_seed("%s|%s|%s" % [WEEKLY_PREFIX, salt, week_key(year, month, day)])


## UTC calendar date for a Unix timestamp. The rollover happens at 00:00 UTC,
## matching Time's own UTC conversion, so replays never depend on local time.
static func date_from_unix(unix_s: int) -> Dictionary:
	var d := Time.get_date_dict_from_unix_time(unix_s)
	return {
		"year": int(d.get("year", 1970)),
		"month": int(d.get("month", 1)),
		"day": int(d.get("day", 1)),
	}


## Deterministically picks up to `count` distinct modifiers from `pool`, without
## duplicates and without touching gameplay RNG state. The same seed and pool
## always yield the same list in the same order.
static func modifier_pick(seed: int, pool: Array[String], count: int) -> Array[String]:
	var out: Array[String] = []
	if count <= 0 or pool.is_empty():
		return out
	var unique: Array[String] = []
	for item in pool:
		if not unique.has(item):
			unique.append(item)
	var shuffled: Array[String] = unique.duplicate()
	for i in range(shuffled.size() - 1, 0, -1):
		var j := posmod(_fnv1a_64("%d|%d" % [seed, i]), i + 1)
		var tmp := shuffled[i]
		shuffled[i] = shuffled[j]
		shuffled[j] = tmp
	for i in mini(count, shuffled.size()):
		out.append(shuffled[i])
	return out


## FNV-1a over the UTF-8 bytes of `text`, as a 64-bit two's-complement int.
static func _fnv1a_64(text: String) -> int:
	var h: int = FNV_OFFSET_64
	for byte in text.to_utf8_buffer():
		h = (h ^ int(byte)) * FNV_PRIME_64
	return h


static func _hashed_seed(text: String) -> int:
	return _fnv1a_64(text) & SEED_MASK


## Days since 1970-01-01 for a proleptic Gregorian date (Howard Hinnant's
## days_from_civil). Independent of Time so date math stays deterministic.
static func _days_from_civil(y: int, m: int, d: int) -> int:
	var year := y - (1 if m <= 2 else 0)
	var era := year / 400
	if year < 0 and year % 400 != 0:
		era -= 1
	var year_of_era := year - era * 400
	var month_prime := m
	if m > 2:
		month_prime -= 3
	else:
		month_prime += 9
	var day_of_year := (153 * month_prime + 2) / 5 + d - 1
	var day_of_era := year_of_era * 365 + year_of_era / 4 - year_of_era / 100 + day_of_year
	return era * 146097 + day_of_era - 719468


## ISO weekday: Monday is 1, Sunday is 7. 1970-01-01 was a Thursday.
static func _iso_weekday(days_since_epoch: int) -> int:
	return ((days_since_epoch + 3) % 7 + 7) % 7 + 1


static func _weeks_in_year(year: int) -> int:
	var jan1_weekday := _iso_weekday(_days_from_civil(year, 1, 1))
	if jan1_weekday == 4 or (jan1_weekday == 3 and _is_leap(year)):
		return 53
	return 52


static func _is_leap(year: int) -> bool:
	return year % 4 == 0 and (year % 100 != 0 or year % 400 == 0)
