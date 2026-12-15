extends GutTest
## EVO-AUD-2: VoiceBudget priority tiers, coalescing window, global/per-tier
## caps and deterministic cosmetic variation. Pure logic, no audio device.


func _request(budget: VoiceBudget, hook: String, tier: int, now_s: float,
		key: String, length_s: float = 1.0) -> Dictionary:
	return budget.request(hook, tier, now_s, key, length_s)


func test_priority_order_keeps_warnings_and_damage() -> void:
	var budget := VoiceBudget.new()
	budget.max_voices = 4
	var warn := _request(budget, "boss_warning", VoiceBudget.TIER_CRITICAL_WARNING, 0.0, "warn")
	assert_true(bool(warn["play"]), "critical warning plays")
	var hurt := _request(budget, "player_die", VoiceBudget.TIER_PLAYER_DAMAGE, 0.0, "hurt")
	assert_true(bool(hurt["play"]), "player damage plays")
	var routine := _request(budget, "hit", VoiceBudget.TIER_ROUTINE_IMPACT, 0.0, "hit")
	assert_true(bool(routine["play"]), "routine impact plays")
	var cosmetic := _request(budget, "graze", VoiceBudget.TIER_COSMETIC, 0.0, "graze")
	assert_true(bool(cosmetic["play"]), "cosmetic plays while room exists")
	assert_eq(budget.active_count(0.0), 4, "budget is full")

	var modifier := _request(budget, "power_up", VoiceBudget.TIER_MODIFIER, 0.01, "mod")
	assert_true(bool(modifier["play"]), "modifier steals a slot")
	assert_eq(int(modifier["steal_voice_id"]), 4, "cosmetic voice stolen first")

	var next_routine := _request(budget, "hit", VoiceBudget.TIER_ROUTINE_IMPACT, 0.02, "hit2")
	assert_true(bool(next_routine["play"]), "routine steals an equal-tier slot")
	assert_eq(int(next_routine["steal_voice_id"]), 3, "older routine voice stolen")
	assert_eq(budget.active_count(0.02), 4, "still capped at four")

	var refused := _request(budget, "graze", VoiceBudget.TIER_COSMETIC, 0.03, "graze2")
	assert_false(bool(refused["play"]), "cosmetic does not steal a more important tier")
	assert_eq(int(refused["steal_voice_id"]), -1, "no steal when refused")
	assert_eq(budget.active_count(0.03), 4, "refused request changes nothing")

	var protected_budget := VoiceBudget.new()
	protected_budget.max_voices = 2
	assert_true(bool(_request(protected_budget, "boss_warning", VoiceBudget.TIER_CRITICAL_WARNING, 0.0, "a")["play"]))
	assert_true(bool(_request(protected_budget, "player_die", VoiceBudget.TIER_PLAYER_DAMAGE, 0.0, "b")["play"]))
	var over := _request(protected_budget, "hit", VoiceBudget.TIER_ROUTINE_IMPACT, 0.0, "c")
	assert_false(bool(over["play"]), "lower tiers never steal tier 1-2")
	assert_eq(protected_budget.active_count(0.0), 2, "protected voices remain")
	var warn_over := _request(protected_budget, "boss_warning", VoiceBudget.TIER_CRITICAL_WARNING, 0.0, "d")
	assert_false(bool(warn_over["play"]), "tier 1-2 voices are never stolen, even by tier 1")


func test_rapid_events_coalesce_in_window() -> void:
	var budget := VoiceBudget.new()
	var first := _request(budget, "hit", VoiceBudget.TIER_ROUTINE_IMPACT, 1.0, "impact_a")
	assert_true(bool(first["play"]), "first request starts a voice")
	assert_eq(int(first["coalesced_count"]), 0, "first request has no repeats")

	var second := _request(budget, "hit", VoiceBudget.TIER_ROUTINE_IMPACT, 1.01, "impact_a")
	assert_false(bool(second["play"]), "repeat inside window folds into the live voice")
	assert_eq(int(second["coalesced_count"]), 1, "repeat count increments")
	var third := _request(budget, "hit", VoiceBudget.TIER_ROUTINE_IMPACT, 1.02, "impact_a")
	assert_false(bool(third["play"]), "third repeat still folds")
	assert_eq(int(third["coalesced_count"]), 2, "count accumulates")
	var edge := _request(budget, "hit", VoiceBudget.TIER_ROUTINE_IMPACT, 1.04, "impact_a")
	assert_false(bool(edge["play"]), "window boundary still coalesces")
	assert_eq(int(edge["coalesced_count"]), 3, "count includes boundary repeat")
	assert_eq(budget.active_count(1.0), 1, "coalescing creates one voice")
	assert_eq(budget.coalesced_count_for(1), 3, "voice holds the coalesced count")

	var other := _request(budget, "hit", VoiceBudget.TIER_ROUTINE_IMPACT, 1.02, "impact_b")
	assert_true(bool(other["play"]), "different key is not coalesced")
	assert_eq(budget.active_count(1.02), 2, "second key gets its own voice")

	var after := _request(budget, "hit", VoiceBudget.TIER_ROUTINE_IMPACT, 1.05, "impact_a")
	assert_true(bool(after["play"]), "request after the window starts a new voice")
	assert_eq(int(after["coalesced_count"]), 0, "new voice resets the count")
	assert_eq(budget.active_count(1.05), 3, "new voice added")

	var unkeyed_a := _request(budget, "hit", VoiceBudget.TIER_ROUTINE_IMPACT, 1.06, "")
	var unkeyed_b := _request(budget, "hit", VoiceBudget.TIER_ROUTINE_IMPACT, 1.07, "")
	assert_true(bool(unkeyed_a["play"]) and bool(unkeyed_b["play"]), "empty key never coalesces")


func test_budget_is_bounded_and_deterministic() -> void:
	var budget := VoiceBudget.new()
	assert_eq(budget.max_voices, VoiceBudget.DEFAULT_MAX_VOICES, "default global cap is 24")
	for i in 100:
		var tier := VoiceBudget.TIER_MODIFIER + (i % 3)
		_request(budget, "hit", tier, 0.0, "k%d" % i)
	assert_eq(budget.active_count(0.0), VoiceBudget.DEFAULT_MAX_VOICES, "global cap bounds voices")

	var tier_budget := VoiceBudget.new()
	tier_budget.max_voices = 200
	for i in 60:
		_request(tier_budget, "graze", VoiceBudget.TIER_COSMETIC, 0.0, "c%d" % i)
	assert_eq(tier_budget.active_count_in_tier(VoiceBudget.TIER_COSMETIC, 0.0),
		VoiceBudget.TIER_CAPS[VoiceBudget.TIER_COSMETIC], "per-tier cap bounds cosmetic voices")
	assert_eq(tier_budget.active_count(0.0), tier_budget.tier_cap(VoiceBudget.TIER_COSMETIC))

	var a := VoiceBudget.new()
	var b := VoiceBudget.new()
	var tiers := [1, 2, 3, 4, 5, 6, 7, 6, 6, 4, 2, 7, 5, 5, 3, 1]
	for i in tiers.size():
		var t: float = 0.01 * float(i)
		var ra := _request(a, "hook_%d" % (i % 5), int(tiers[i]), t, "key_%d" % (i % 4))
		var rb := _request(b, "hook_%d" % (i % 5), int(tiers[i]), t, "key_%d" % (i % 4))
		assert_eq(ra, rb, "request %d is deterministic" % i)
		assert_eq(a.active_count(t), b.active_count(t), "active count %d matches" % i)

	var rng_a := RandomNumberGenerator.new()
	var rng_b := RandomNumberGenerator.new()
	rng_a.seed = 4242
	rng_b.seed = 4242
	var expected_rng := RandomNumberGenerator.new()
	expected_rng.seed = 4242
	for i in 20:
		var want := clampf(1.0 + expected_rng.randf_range(-0.06, 0.06), 0.25, 4.0)
		var pa := a.varied_pitch(rng_a)
		var pb := b.varied_pitch(rng_b)
		assert_almost_eq(pa, pb, 0.00001, "varied pitch is deterministic for the same seed")
		assert_almost_eq(pa, want, 0.00001, "variation consumes only the passed RNG")
		assert_true(pa >= VoiceBudget.MIN_PITCH and pa <= VoiceBudget.MAX_PITCH,
			"varied pitch stays in range")
