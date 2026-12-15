extends GutTest


func test_opening_matches_telegraph_and_allows_chip() -> void:
	var barrier := RotatingBarrier.new(123)
	var gap := barrier.opening(0)
	assert_eq(gap, RotatingBarrier.new(123).opening(0))
	assert_gt(float(gap.half_width), PI / 6)
	assert_eq(barrier.damage_scale(0, gap.angle), 1.0)
	assert_between(barrier.damage_scale(0, gap.angle + PI), 0.01, 0.99)
	assert_eq(barrier.damage_scale(120, gap.angle + PI), 1.0)
