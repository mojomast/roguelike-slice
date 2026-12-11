extends GutTest


func test_bolt_keeps_endpoints_and_is_seeded() -> void:
	var a := RandomNumberGenerator.new()
	a.seed = 5
	var b := RandomNumberGenerator.new()
	b.seed = 5
	var p1 := LightningArcBlock.generate_bolt(Vector2(0, 0), Vector2(400, 0), 4, 0.25, a)
	var p2 := LightningArcBlock.generate_bolt(Vector2(0, 0), Vector2(400, 0), 4, 0.25, b)
	assert_eq(p1.size(), 17, "2^levels + 1 points")
	assert_eq(p1[0], Vector2(0, 0))
	assert_eq(p1[p1.size() - 1], Vector2(400, 0))
	assert_eq(p1, p2)


func test_jitter_stays_bounded() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 1
	var pts := LightningArcBlock.generate_bolt(Vector2.ZERO, Vector2(300, 0), 5, 0.25, rng)
	for p in pts:
		assert_lt(absf(p.y), 300.0 * 0.25 * 2.0)
