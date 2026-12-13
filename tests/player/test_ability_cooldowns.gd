extends GutTest
## AbilityCooldowns is a standalone tracker: fixed-step ticking, one charge at
## a time, and a hard cap on cooldown reduction.

const CD := 2.0


func _make() -> AbilityCooldowns:
	var cooldowns := AbilityCooldowns.new()
	cooldowns.define("dash", CD)
	return cooldowns


func test_cooldown_blocks_until_ready() -> void:
	var cooldowns := _make()
	assert_eq(cooldowns.charges("dash"), 1)
	assert_true(cooldowns.try_use("dash"))
	assert_false(cooldowns.try_use("dash"), "the single charge is spent")
	assert_almost_eq(cooldowns.remaining("dash"), CD, 0.001)
	cooldowns.tick(CD * 0.5)
	assert_false(cooldowns.try_use("dash"), "still recharging halfway through")
	assert_almost_eq(cooldowns.remaining("dash"), CD * 0.5, 0.001)
	cooldowns.tick(CD * 0.5)
	assert_eq(cooldowns.charges("dash"), 1)
	assert_almost_eq(cooldowns.remaining("dash"), 0.0, 0.001)
	assert_true(cooldowns.try_use("dash"), "ready again after one full period")


func test_charges_regenerate_one_at_a_time() -> void:
	var cooldowns := AbilityCooldowns.new()
	cooldowns.define("bomb", CD, 3)
	assert_eq(cooldowns.charges("bomb"), 3)
	assert_true(cooldowns.try_use("bomb"))
	assert_true(cooldowns.try_use("bomb"))
	assert_true(cooldowns.try_use("bomb"))
	assert_eq(cooldowns.charges("bomb"), 0)
	cooldowns.tick(CD * 2.5)
	assert_eq(cooldowns.charges("bomb"), 1, "a long tick still grants only one charge")
	cooldowns.tick(CD)
	assert_eq(cooldowns.charges("bomb"), 2)
	cooldowns.tick(CD)
	assert_eq(cooldowns.charges("bomb"), 3)
	cooldowns.tick(CD)
	assert_eq(cooldowns.charges("bomb"), 3, "charges never exceed the maximum")


func test_cooldown_reduction_is_capped() -> void:
	var cooldowns := _make()
	cooldowns.set_cooldown_reduction(9.0)
	var capped_period := CD * (1.0 - AbilityCooldowns.MAX_CDR)
	assert_true(cooldowns.try_use("dash"))
	assert_almost_eq(cooldowns.remaining("dash"), capped_period, 0.001,
		"reduction clamps to MAX_CDR")
	cooldowns.tick(capped_period - 0.01)
	assert_eq(cooldowns.charges("dash"), 0, "capped reduction is not an instant refill")
	cooldowns.tick(0.02)
	assert_eq(cooldowns.charges("dash"), 1)

	cooldowns.set_cooldown_reduction(-2.0)
	assert_true(cooldowns.try_use("dash"))
	assert_almost_eq(cooldowns.remaining("dash"), CD, 0.001,
		"negative reduction clamps to zero")


func test_unknown_ability_is_rejected() -> void:
	var cooldowns := _make()
	assert_false(cooldowns.try_use("bomb"), "unknown ids are rejected quietly")
	assert_eq(cooldowns.charges("bomb"), 0)
	assert_almost_eq(cooldowns.remaining("bomb"), 0.0, 0.001)
	cooldowns.tick(CD)
	assert_false(cooldowns.try_use("bomb"))
	assert_eq(cooldowns.charges("dash"), 1, "unknown ids do not disturb known ones")
