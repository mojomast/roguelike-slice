extends GutTest

const BASE := int(BulletCancelRules.REASON_VALUES["phase_end"])


func test_boss_phase_end_cancels_bullets_into_points() -> void:
	var bullets := [
		{"kind": "orb", "pos": Vector2(10, 20)},
		{"kind": "orb", "pos": Vector2(30, 40)},
		{"kind": "needle", "pos": Vector2(50, 60)},
	]
	var result := BulletCancelRules.cancel(bullets, "phase_end", 0)
	assert_eq(result["cancelled"], 3, "every normal bullet is cancelled")
	assert_eq(result["points"], 3 * BASE, "each cancelled bullet pays the reason value")
	assert_eq(result["spawns"].size(), 3, "one pickup per cancelled bullet under the cap")
	assert_true(result["spawns"].has(Vector2(10, 20)))
	assert_true(result["spawns"].has(Vector2(50, 60)))
	assert_true((result["kept"] as Array).is_empty(), "nothing is kept when none are exempt")


func test_cancel_value_scales_with_chain() -> void:
	var bullets := [
		{"kind": "orb", "pos": Vector2.ZERO},
		{"kind": "orb", "pos": Vector2.ONE},
	]
	var plain := BulletCancelRules.cancel(bullets, "phase_end", 0)
	var chained := BulletCancelRules.cancel(bullets, "phase_end", 2)
	assert_eq(plain["points"], 2 * BASE)
	var expected := int(round(2.0 * float(BASE) * (1.0 + 2.0 * BulletCancelRules.CHAIN_STEP)))
	assert_eq(chained["points"], expected, "chain steps multiply the payout")
	var capped := BulletCancelRules.cancel(bullets, "phase_end", 1000)
	assert_eq(capped["points"], int(round(2.0 * float(BASE) * BulletCancelRules.CHAIN_CAP)))
	assert_almost_eq(BulletCancelRules.chain_multiplier(1000), BulletCancelRules.CHAIN_CAP, 0.001)


func test_cancel_respects_exempt_kinds() -> void:
	var laser := {"kind": "laser", "pos": Vector2(5, 5)}
	var orb := {"kind": "orb", "pos": Vector2(7, 7)}
	var result := BulletCancelRules.cancel([laser, orb], "bomb", 0)
	assert_eq(result["cancelled"], 1, "only non-exempt bullets are cancelled")
	assert_eq(result["points"], int(BulletCancelRules.REASON_VALUES["bomb"]))
	var kept: Array = result["kept"]
	assert_eq(kept.size(), 1, "the laser survives")
	assert_eq(kept[0]["kind"], "laser")
	assert_eq(kept[0]["pos"], Vector2(5, 5), "kept bullets come back untouched")


func test_spawns_are_capped() -> void:
	var bullets := []
	for i in 20:
		bullets.append({"kind": "orb", "pos": Vector2(float(i), 0.0)})
	var result := BulletCancelRules.cancel(bullets, "bomb", 0)
	assert_eq(result["cancelled"], 20)
	var spawns: Array = result["spawns"]
	assert_eq(spawns.size(), BulletCancelRules.MAX_SPAWNS, "spawns are capped")
	assert_eq(spawns[0], Vector2(0.0, 0.0), "sampling starts at the first bullet")
	assert_eq(spawns[spawns.size() - 1], Vector2(17.0, 0.0), "sampling stays evenly spread")
	for i in range(1, spawns.size()):
		assert_gt(spawns[i].x, spawns[i - 1].x, "sampled positions keep their order")
