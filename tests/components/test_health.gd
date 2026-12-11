extends GutTest


func test_damage_and_death_signal() -> void:
	var h: Health = autofree(Health.new())
	h.max_hp = 3.0
	h.reset()
	watch_signals(h)
	assert_false(h.damage(1.0))
	assert_almost_eq(h.fraction(), 2.0 / 3.0, 0.001)
	assert_true(h.damage(5.0))
	assert_signal_emitted(h, "died")


func test_invulnerability_timer_blocks_damage() -> void:
	var h: Health = autofree(Health.new())
	h.max_hp = 2.0
	h.reset()
	h.invulnerable_time = 0.5
	assert_false(h.damage(5.0))
	assert_almost_eq(h.fraction(), 1.0, 0.001, "no damage while invulnerable")
	h.tick(0.6, null)
	assert_true(h.damage(5.0))
