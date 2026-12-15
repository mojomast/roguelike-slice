extends GutTest


func test_chain_multiplier_is_bounded_and_resets_on_miss() -> void:
	var chain := ReflectChain.new()
	var first := chain.note_reflect(0.0, false)
	assert_eq(int(first["chain"]), 1)
	assert_almost_eq(float(first["multiplier"]), 1.0, 0.0001)
	for i in 30:
		var now := float(i + 1) * 0.1
		var payload := chain.note_reflect(now, false)
		assert_lte(float(payload["multiplier"]), ReflectChain.MAX_MULT, "multiplier stays bounded")
	assert_eq(chain.chain, 31)
	assert_almost_eq(chain.multiplier(), ReflectChain.MAX_MULT, 0.0001)
	chain.note_miss()
	assert_eq(chain.chain, 0, "a miss resets the chain")
	var restarted := chain.note_reflect(3.2, false)
	assert_eq(int(restarted["chain"]), 1, "the next reflect starts a fresh chain")
	assert_almost_eq(float(restarted["multiplier"]), 1.0, 0.0001)
	var expired := chain.note_reflect(3.2 + ReflectChain.CHAIN_WINDOW_S + 0.1, false)
	assert_eq(int(expired["chain"]), 1, "an idle window expires the chain")
	assert_almost_eq(float(expired["multiplier"]), 1.0, 0.0001)


func test_perfect_reflect_grants_bonus_payload() -> void:
	var chain := ReflectChain.new()
	var payload := chain.note_reflect(1.0, true)
	assert_eq(int(payload["chain"]), 1)
	assert_almost_eq(float(payload["multiplier"]), 1.0, 0.0001)
	assert_almost_eq(float(payload["damage_mult"]), ReflectChain.PERFECT_DAMAGE_MULT, 0.0001)
	assert_eq(int(payload["hitstop_frames"]), ReflectChain.PERFECT_HITSTOP_FRAMES)
	assert_lte(int(payload["hitstop_frames"]), ReflectChain.PERFECT_HITSTOP_FRAMES, "hit-stop is capped")
	assert_eq(int(payload["energy"]), ReflectChain.PERFECT_ENERGY)
	assert_almost_eq(float(payload["charge_accel_s"]), ReflectChain.PERFECT_CHARGE_ACCEL_S, 0.0001)
	assert_eq(int(payload["bonus_score"]), ReflectChain.PERFECT_BONUS_SCORE)
	var second := chain.note_reflect(1.2, true)
	assert_eq(int(second["chain"]), 2)
	assert_almost_eq(float(second["multiplier"]), 1.25, 0.0001)
	assert_eq(int(second["bonus_score"]),
			int(round(float(ReflectChain.PERFECT_BONUS_SCORE) * 1.25)))
	var normal := chain.note_reflect(1.4, false)
	assert_eq(int(normal["chain"]), 3)
	assert_almost_eq(float(normal["damage_mult"]), ReflectChain.NORMAL_DAMAGE_MULT, 0.0001)
	assert_eq(int(normal["hitstop_frames"]), 0)
	assert_eq(int(normal["energy"]), 0)
	assert_almost_eq(float(normal["charge_accel_s"]), 0.0, 0.0001)
	assert_eq(int(normal["bonus_score"]), 0, "non-perfect reflect grants no bonus")
