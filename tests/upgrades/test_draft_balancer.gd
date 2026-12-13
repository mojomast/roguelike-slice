extends GutTest
## PITY-2: DraftBalancer weights offers by recent history and build synergy.
## The balancer is standalone; every candidate is a plain {id, tags, weight}.


func _candidate(id: String, tags: Array = [], weight: float = 1.0) -> Dictionary:
	return {"id": id, "tags": tags, "weight": weight}


func test_recent_offers_are_down_weighted() -> void:
	var balancer := DraftBalancer.new()
	var candidates := [_candidate("a"), _candidate("b")]
	var before := balancer.weights_for(candidates, {})
	assert_almost_eq(float(before["a"]), 1.0, 0.0001, "fresh candidates keep base weight")

	balancer.note_offered(["a"])
	var after := balancer.weights_for(candidates, {})
	assert_almost_eq(float(after["a"]), DraftBalancer.RECENT_PENALTY, 0.0001,
		"a just-offered card is discounted")
	assert_almost_eq(float(after["b"]), 1.0, 0.0001, "other cards are untouched")

	for i in DraftBalancer.RECENT_WINDOW:
		balancer.note_offered(["filler_%d" % i])
	var recovered := balancer.weights_for(candidates, {})
	assert_almost_eq(float(recovered["a"]), 1.0, 0.0001,
		"the discount expires once the card leaves the recent window")


func test_build_synergy_boosts_matching_tags() -> void:
	var balancer := DraftBalancer.new()
	var candidates := [
		_candidate("plain", []),
		_candidate("weapon", ["weapon"]),
		_candidate("both", ["weapon", "power"]),
		_candidate("all", ["weapon", "power", "armor", "speed", "drone"]),
	]
	var owned := {"weapon": 1, "power": 1}
	var weights := balancer.weights_for(candidates, owned)
	assert_almost_eq(float(weights["plain"]), 1.0, 0.0001, "no shared tags, base weight")
	assert_almost_eq(float(weights["weapon"]), 1.0 + DraftBalancer.SYNERGY_BONUS, 0.0001,
		"one shared tag adds one bonus step")
	assert_almost_eq(float(weights["both"]),
		minf(1.0 + 2.0 * DraftBalancer.SYNERGY_BONUS, DraftBalancer.MAX_SYNERGY), 0.0001,
		"two shared tags add two bonus steps")
	assert_gt(float(weights["both"]), float(weights["weapon"]), "more matching tags weigh more")

	var stacked := balancer.weights_for(
		[_candidate("all", ["weapon", "power", "armor", "speed", "drone"])],
		{"weapon": 1, "power": 1, "armor": 1, "speed": 1, "drone": 1})
	assert_almost_eq(float(stacked["all"]), DraftBalancer.MAX_SYNERGY, 0.0001,
		"synergy is capped at MAX_SYNERGY")

	var names := balancer.weights_for([_candidate("weapon", ["weapon"])], {&"weapon": 1})
	assert_almost_eq(float(names["weapon"]), 1.0 + DraftBalancer.SYNERGY_BONUS, 0.0001,
		"StringName owned tags match String candidate tags")


func test_draft_is_deterministic_and_unique() -> void:
	var candidates := [
		_candidate("a", ["weapon"]),
		_candidate("b", ["power"]),
		_candidate("c", ["weapon", "power"]),
		_candidate("d", []),
		_candidate("e", ["armor"], 2.0),
		_candidate("f", ["speed"]),
		_candidate("g", ["weapon"]),
		_candidate("h", ["power"]),
	]
	var owned := {"weapon": 1}
	var one := DraftBalancer.new()
	var two := DraftBalancer.new()
	var rng_one := RandomNumberGenerator.new()
	var rng_two := RandomNumberGenerator.new()
	rng_one.seed = 424242
	rng_two.seed = 424242
	for i in 6:
		var first := one.draft(rng_one, candidates, owned, 3)
		var second := two.draft(rng_two, candidates, owned, 3)
		assert_eq(first.size(), 3, "draft fills the requested count")
		assert_eq(first, second, "same seed and history give the same offer")
		var seen := {}
		for id in first:
			assert_false(seen.has(id), "offers are unique")
			seen[id] = true


func test_history_round_trips() -> void:
	var balancer := DraftBalancer.new()
	balancer.note_offered(["alpha", "beta"])
	balancer.note_offered([&"gamma"])
	var data := balancer.to_dict()

	var restored := DraftBalancer.new()
	restored.from_dict(data)
	assert_eq(restored.to_dict(), data, "history survives a dict round trip")
	assert_eq(JSON.stringify(restored.to_dict()), JSON.stringify(data),
		"history is JSON-safe")

	var candidates := [_candidate("alpha"), _candidate("fresh")]
	assert_eq(restored.weights_for(candidates, {}), balancer.weights_for(candidates, {}),
		"restored history weights cards the same way")
	var weights := restored.weights_for(candidates, {})
	assert_almost_eq(float(weights["alpha"]), DraftBalancer.RECENT_PENALTY, 0.0001,
		"restored history still discounts earlier offers")
