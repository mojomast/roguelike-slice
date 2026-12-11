extends GutTest


func test_parses_all_flags() -> void:
	var a := CliArgs.parse(PackedStringArray(["--seed=1234", "--autoplay", "--film", "--skin=neon"]))
	assert_eq(a.seed, 1234)
	assert_true(a.autoplay)
	assert_true(a.film)
	assert_eq(a.skin, "neon")


func test_defaults() -> void:
	var a := CliArgs.parse(PackedStringArray())
	assert_eq(a.seed, -1)
	assert_false(a.autoplay)
	assert_false(a.film)
	assert_eq(a.skin, "")
