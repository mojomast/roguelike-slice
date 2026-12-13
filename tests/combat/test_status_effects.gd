extends GutTest


func test_burn_ticks_and_expires() -> void:
	var fx: StatusEffects = autofree(StatusEffects.new())
	fx.apply(StatusEffects.Kind.BURN, 10.0, 1.0)
	assert_true(fx.is_active(StatusEffects.Kind.BURN))

	var first := fx.tick(0.25)
	assert_almost_eq(float(first.damage), 2.5, 0.001, "10 dps for a quarter second")
	assert_false(first.expired.has(StatusEffects.Kind.BURN))
	assert_almost_eq(float(first.speed_mult), 1.0, 0.001)

	var rest := fx.tick(1.0)
	assert_almost_eq(float(rest.damage), 7.5, 0.001, "only the 0.75 s left burns")
	assert_true(rest.expired.has(StatusEffects.Kind.BURN))
	assert_false(fx.is_active(StatusEffects.Kind.BURN))

	var after := fx.tick(1.0)
	assert_eq(float(after.damage), 0.0, "a dead burn deals nothing")
	assert_eq((after.expired as Array).size(), 0, "expiry is reported once")


func test_slow_stacks_with_cap() -> void:
	var fx: StatusEffects = autofree(StatusEffects.new())
	assert_almost_eq(float(fx.tick(0.0).speed_mult), 1.0, 0.001, "no slow, full speed")

	fx.apply(StatusEffects.Kind.SLOW, 1.0, 2.0)
	var one := float(fx.tick(0.1).speed_mult)
	assert_lt(one, 1.0, "one stack slows")

	fx.apply(StatusEffects.Kind.SLOW, 1.0, 2.0)
	var two := float(fx.tick(0.1).speed_mult)
	assert_lt(two, one, "a second stack slows more")
	assert_gt(two, StatusEffects.SLOW_MIN_MULT, "stays above the floor")

	for _i in 10:
		fx.apply(StatusEffects.Kind.SLOW, 1.0, 2.0)
	var capped := float(fx.tick(0.1).speed_mult)
	fx.apply(StatusEffects.Kind.SLOW, 1.0, 2.0)
	var still_capped := float(fx.tick(0.1).speed_mult)
	assert_almost_eq(still_capped, capped, 0.0001, "extra stacks past the cap change nothing")

	var done := fx.tick(5.0)
	assert_true(done.expired.has(StatusEffects.Kind.SLOW))
	assert_almost_eq(float(done.speed_mult), 1.0, 0.001, "slow clears on expiry")


func test_shock_chains_to_neighbours_deterministically() -> void:
	var fx: StatusEffects = autofree(StatusEffects.new())
	assert_eq(fx.chain_targets(Vector2.ZERO, []), [] as Array, "inactive shock chains nowhere")

	fx.apply(StatusEffects.Kind.SHOCK, 5.0, 1.0)
	assert_almost_eq(fx.shock_power(), 5.0, 0.001)
	var neighbours: Array = [
		{"id": 8, "pos": Vector2(240, 0)},
		{"id": 99, "pos": Vector2(2000, 0)},
		{"id": 2, "pos": Vector2(160, 0)},
		{"id": 4, "pos": Vector2(80, 0)},
		{"id": 1, "pos": Vector2(320, 0)},
	]
	var chain := fx.chain_targets(Vector2.ZERO, neighbours)
	var reversed: Array = neighbours.duplicate()
	reversed.reverse()
	var chain_again := fx.chain_targets(Vector2.ZERO, reversed)

	var ids: Array[int] = []
	for hit in chain:
		ids.append(int(hit.id))
	assert_eq(ids, [4, 2, 8] as Array[int], "nearest first, capped at CHAIN_COUNT")

	assert_eq(chain.size(), StatusEffects.CHAIN_COUNT)
	assert_almost_eq(float(chain[0].damage_mult), StatusEffects.CHAIN_FIRST_MULT, 0.0001)
	var expected := StatusEffects.CHAIN_FIRST_MULT
	for i in chain.size():
		assert_almost_eq(float(chain[i].damage_mult), expected, 0.0001, "falloff per hop")
		expected *= StatusEffects.CHAIN_HOP_FALLOFF

	assert_almost_eq(float(chain_again[0].damage_mult), float(chain[0].damage_mult), 0.0001)
	assert_eq(chain_again.size(), chain.size())
	for i in chain.size():
		assert_eq(int(chain_again[i].id), int(chain[i].id), "input order cannot change the chain")


func test_clear_removes_everything() -> void:
	var fx: StatusEffects = autofree(StatusEffects.new())
	fx.apply(StatusEffects.Kind.BURN, 10.0, 5.0)
	fx.apply(StatusEffects.Kind.SLOW, 1.0, 5.0)
	fx.apply(StatusEffects.Kind.SHOCK, 5.0, 5.0)
	assert_true(fx.is_active(StatusEffects.Kind.BURN))
	assert_true(fx.is_active(StatusEffects.Kind.SLOW))
	assert_true(fx.is_active(StatusEffects.Kind.SHOCK))

	fx.clear()

	assert_false(fx.is_active(StatusEffects.Kind.BURN))
	assert_false(fx.is_active(StatusEffects.Kind.SLOW))
	assert_false(fx.is_active(StatusEffects.Kind.SHOCK))
	var state := fx.tick(1.0)
	assert_eq(float(state.damage), 0.0)
	assert_almost_eq(float(state.speed_mult), 1.0, 0.001)
	assert_eq((state.expired as Array).size(), 0)
	assert_eq(fx.chain_targets(Vector2.ZERO, [{"id": 1, "pos": Vector2(10, 0)}]), [] as Array)
	assert_almost_eq(fx.shock_power(), 0.0, 0.001)
