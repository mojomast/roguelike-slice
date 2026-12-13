extends GutTest
## DailySeed is pure: date-derived daily and weekly seeds, ISO week keys and
## deterministic modifier picks. No clock reads, so every case is reproducible.

const POOL: Array[String] = [
	"glass_cannon", "slow_time", "double_shot", "extra_shield", "magnet",
]


func test_same_date_same_seed() -> void:
	var a := DailySeed.seed_for_date(2026, 12, 13)
	var b := DailySeed.seed_for_date(2026, 12, 13)
	assert_eq(a, b)
	assert_eq(a, DailySeed.seed_for_date(2026, 12, 13, DailySeed.DEFAULT_SALT))
	assert_true(a >= 0)
	assert_true(a <= DailySeed.SEED_MASK)
	assert_ne(a, DailySeed.seed_for_date(2026, 12, 13, "another-salt"))


func test_adjacent_dates_differ_and_rollover_is_utc() -> void:
	assert_ne(DailySeed.seed_for_date(2026, 12, 13), DailySeed.seed_for_date(2026, 12, 14))
	assert_ne(DailySeed.seed_for_date(2025, 12, 31), DailySeed.seed_for_date(2026, 1, 1))
	assert_eq(DailySeed.date_from_unix(0), {"year": 1970, "month": 1, "day": 1})
	assert_eq(DailySeed.date_from_unix(86399), {"year": 1970, "month": 1, "day": 1})
	assert_eq(DailySeed.date_from_unix(86400), {"year": 1970, "month": 1, "day": 2})
	assert_eq(DailySeed.date_from_unix(1767225599), {"year": 2025, "month": 12, "day": 31})
	assert_eq(DailySeed.date_from_unix(1767225600), {"year": 2026, "month": 1, "day": 1})


func test_weekly_seed_shared_across_week() -> void:
	assert_eq(DailySeed.week_key(2026, 12, 13), "2026-W50")
	assert_eq(DailySeed.week_key(2026, 12, 14), "2026-W51")
	assert_eq(DailySeed.week_key(2026, 12, 20), "2026-W51")
	var monday := DailySeed.seed_for_week(2026, 12, 14)
	assert_eq(monday, DailySeed.seed_for_week(2026, 12, 20))
	assert_eq(monday, DailySeed.seed_for_week(2026, 12, 14, DailySeed.DEFAULT_SALT))
	assert_ne(monday, DailySeed.seed_for_week(2026, 12, 21))
	assert_eq(DailySeed.week_key(2021, 1, 1), "2020-W53")
	assert_eq(DailySeed.week_key(2026, 12, 28), "2026-W53")
	assert_eq(DailySeed.week_key(2025, 12, 31), "2026-W01")
	assert_eq(
		DailySeed.seed_for_week(2025, 12, 31),
		DailySeed.seed_for_week(2026, 1, 1),
	)


func test_modifier_pick_is_stable() -> void:
	var first := DailySeed.modifier_pick(424242, POOL, 3)
	assert_eq(first.size(), 3)
	assert_eq(first, DailySeed.modifier_pick(424242, POOL, 3))
	var seen: Array[String] = []
	for item in first:
		assert_true(POOL.has(item))
		assert_false(seen.has(item))
		seen.append(item)
	var all := DailySeed.modifier_pick(424242, POOL, 99)
	assert_eq(all.size(), POOL.size())
	var empty: Array[String] = []
	assert_eq(DailySeed.modifier_pick(424242, POOL, 0), empty)
	assert_eq(DailySeed.modifier_pick(424242, empty, 2), empty)
