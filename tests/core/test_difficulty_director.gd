extends GutTest


func _pump(director: DifficultyDirector, steps: int, dt: float) -> void:
	for i in steps:
		director.on_kill()
		director.on_graze()
		director.tick(dt)


func test_pressure_rises_on_good_play() -> void:
	var d := DifficultyDirector.new()
	d.enabled = true
	var start := d.intensity()
	_pump(d, 40, 0.1)
	assert_gt(d.intensity(), start, "good play should raise intensity")
	assert_gt(d.intensity(), 0.5, "a long kill and graze streak should reach high pressure")
	assert_gt(d.spawn_rate_mult(), DifficultyDirector.SPAWN_RATE_MIN)


func test_pressure_falls_after_deaths() -> void:
	var d := DifficultyDirector.new()
	d.enabled = true
	_pump(d, 40, 0.1)
	var peak := d.intensity()
	assert_gt(peak, 0.5)
	for i in 3:
		d.on_death()
		d.tick(0.05)
	assert_lt(d.intensity(), peak, "deaths should lower intensity")
	assert_lt(d.intensity(), 0.2, "repeated deaths should drop pressure near the floor")


func test_output_is_clamped_and_smoothed() -> void:
	var d := DifficultyDirector.new()
	d.enabled = true
	for i in 200:
		d.on_kill()
	d.tick(0.01)
	var first_step := d.intensity()
	assert_gt(first_step, DifficultyDirector.MIN_INTENSITY, "some pressure should register")
	assert_lt(first_step, DifficultyDirector.MAX_INTENSITY, "a single tick must not snap to the target")

	for i in 400:
		d.on_kill()
		d.tick(0.1)
	assert_gte(d.intensity(), DifficultyDirector.MIN_INTENSITY)
	assert_lte(d.intensity(), DifficultyDirector.MAX_INTENSITY)
	assert_gt(d.intensity(), 0.9, "sustained pressure should approach the ceiling")

	assert_gte(d.spawn_rate_mult(), DifficultyDirector.SPAWN_RATE_MIN)
	assert_lte(d.spawn_rate_mult(), DifficultyDirector.SPAWN_RATE_MAX)
	assert_gte(d.bullet_speed_mult(), DifficultyDirector.BULLET_SPEED_MIN)
	assert_lte(d.bullet_speed_mult(), DifficultyDirector.BULLET_SPEED_MAX)
	assert_gte(d.drop_bonus(), DifficultyDirector.DROP_BONUS_MIN)
	assert_lte(d.drop_bonus(), DifficultyDirector.DROP_BONUS_MAX)


func test_disabled_is_identity() -> void:
	var d := DifficultyDirector.new()
	assert_false(d.enabled, "the director starts off")
	for i in 100:
		d.on_kill()
		d.on_graze()
		d.on_damage_taken()
		d.on_death()
		d.tick(0.1)
	assert_eq(d.intensity(), DifficultyDirector.MIN_INTENSITY)
	assert_eq(d.spawn_rate_mult(), 1.0)
	assert_eq(d.bullet_speed_mult(), 1.0)
	assert_eq(d.drop_bonus(), 0.0)
