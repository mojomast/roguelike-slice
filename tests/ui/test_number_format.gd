extends GutTest
## NumberFormat display helpers: grouping, compact suffixes, clocks and
## clamped percentages.


func test_thousands_separators_and_negatives() -> void:
	assert_eq(NumberFormat.grouped(0), "0")
	assert_eq(NumberFormat.grouped(7), "7")
	assert_eq(NumberFormat.grouped(999), "999")
	assert_eq(NumberFormat.grouped(1000), "1,000")
	assert_eq(NumberFormat.grouped(1234567), "1,234,567")
	assert_eq(NumberFormat.grouped(-1234), "-1,234")
	assert_eq(NumberFormat.grouped(-1), "-1")
	assert_eq(NumberFormat.grouped(1234, " "), "1 234")
	assert_eq(NumberFormat.grouped(1234, ""), "1234")
	assert_eq(NumberFormat.grouped(-1000000, "."), "-1.000.000")


func test_compact_suffixes_round_correctly() -> void:
	assert_eq(NumberFormat.compact(0), "0")
	assert_eq(NumberFormat.compact(999), "999")
	assert_eq(NumberFormat.compact(1000), "1.0K")
	assert_eq(NumberFormat.compact(1250), "1.2K")
	assert_eq(NumberFormat.compact(125000), "125K")
	assert_eq(NumberFormat.compact(999400), "999K")
	assert_eq(NumberFormat.compact(999999), "1.0M")
	assert_eq(NumberFormat.compact(99500), "99.5K")
	assert_eq(NumberFormat.compact(99960), "100K")
	assert_eq(NumberFormat.compact(1500000), "1.5M")
	assert_eq(NumberFormat.compact(2000000000), "2.0B")
	assert_eq(NumberFormat.compact(-1250), "-1.2K")


func test_time_formatting() -> void:
	assert_eq(NumberFormat.clock(0.0), "0:00")
	assert_eq(NumberFormat.clock(5.0), "0:05")
	assert_eq(NumberFormat.clock(65.0), "1:05")
	assert_eq(NumberFormat.clock(59.99), "0:59")
	assert_eq(NumberFormat.clock(3599.0), "59:59")
	assert_eq(NumberFormat.clock(3600.0), "1:00:00")
	assert_eq(NumberFormat.clock(3661.0), "1:01:01")
	assert_eq(NumberFormat.clock(7325.0), "2:02:05")
	assert_eq(NumberFormat.clock(-10.0), "0:00")


func test_percent_is_clamped() -> void:
	assert_eq(NumberFormat.percent(0.0), "0%")
	assert_eq(NumberFormat.percent(0.5), "50%")
	assert_eq(NumberFormat.percent(1.0), "100%")
	assert_eq(NumberFormat.percent(-0.5), "0%")
	assert_eq(NumberFormat.percent(1.5), "100%")
	assert_eq(NumberFormat.percent(0.125, 1), "12.5%")
	assert_eq(NumberFormat.percent(0.25, 2), "25.00%")
	assert_eq(NumberFormat.percent(2.0, 2), "100.00%")
