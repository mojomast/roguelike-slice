extends GutTest
## ECON-1 contract tests: ScrapEconomy is a pure between-sector shop economy.

const RARITIES := ["common", "uncommon", "rare"]


func test_prices_scale_with_sector() -> void:
	var econ := ScrapEconomy.new()
	for rarity in RARITIES:
		var first := econ.price_for(rarity, 1)
		var second := econ.price_for(rarity, 2)
		var third := econ.price_for(rarity, 3)
		assert_gt(second, first, "%s costs more in sector 2 than sector 1" % rarity)
		assert_gt(third, second, "%s costs more in sector 3 than sector 2" % rarity)
		assert_gt(third, first, "%s price climbs across sectors" % rarity)
	assert_gt(econ.price_for("rare", 1), econ.price_for("common", 1),
		"rarer tiers cost more at the same sector")
	assert_gt(econ.price_for("uncommon", 1), econ.price_for("common", 1),
		"uncommon costs more than common")
	assert_eq(econ.price_for("common", 1),
		int(ScrapEconomy.PRICE_TABLE["common"]),
		"the first sector charges the base table price")
	var deep := econ.price_for("rare", 9)
	assert_gt(deep, econ.price_for("rare", ScrapEconomy.SECTOR_PRICE_MULTIPLIERS.size()),
		"sectors past the multiplier table keep scaling")
	assert_eq(econ.price_for("unknown_rarity", 1), econ.price_for("common", 1),
		"an unknown rarity falls back to the common price")
	assert_eq(econ.price_for(" common ", 1), econ.price_for("common", 1),
		"rarity names are trimmed and case-insensitive")


func test_reroll_cost_escalates_and_resets() -> void:
	var econ := ScrapEconomy.new()
	assert_eq(econ.reroll_cost(), ScrapEconomy.REROLL_BASE_COST,
		"the first reroll costs the base price")
	econ.scrap = 1000
	var first := econ.pay_reroll()
	var second := econ.reroll_cost()
	assert_eq(first, ScrapEconomy.REROLL_BASE_COST, "the first paid reroll charges the base cost")
	assert_eq(econ.rerolls_used, 1, "a paid reroll is counted")
	assert_gt(second, first, "the next reroll costs more")
	assert_eq(econ.pay_reroll(), second, "the second paid reroll charges the escalated cost")
	assert_gt(econ.reroll_cost(), second, "reroll cost keeps escalating")

	econ.new_shop()
	assert_eq(econ.rerolls_used, 0, "new_shop resets the reroll counter")
	assert_eq(econ.reroll_cost(), ScrapEconomy.REROLL_BASE_COST,
		"the first reroll of a new shop costs the base price again")
	assert_eq(econ.scrap, 1000 - first - second,
		"reroll spending persists across the shop reset")


func test_purchase_rules() -> void:
	var econ := ScrapEconomy.new()
	var price := econ.price_for("common", 1)
	assert_false(econ.can_buy(price), "an empty wallet cannot buy")
	assert_false(econ.buy(&"pulse_rounds", price), "buying without scrap fails")
	assert_eq(econ.scrap, 0, "a refused purchase leaves the wallet alone")
	assert_true(econ.owned_ids.is_empty(), "a refused purchase owns nothing")

	econ.earn(price - 1, "sector_clear")
	assert_false(econ.buy(&"pulse_rounds", price), "one scrap short is still too poor")
	assert_eq(econ.scrap, price - 1, "a short purchase costs nothing")

	econ.earn(1, "capsule")
	assert_true(econ.can_buy(price), "exact scrap can afford the price")
	assert_true(econ.buy(&"pulse_rounds", price), "an affordable, unowned id can be bought")
	assert_eq(econ.scrap, 0, "buying spends exactly the price, never below zero")
	assert_true(econ.owns(&"pulse_rounds"), "a bought id is owned")
	assert_eq(econ.earned_for("sector_clear"), price - 1, "earnings are tallied by reason")

	assert_false(econ.buy(&"pulse_rounds", 0), "an owned id cannot be bought twice")
	assert_false(econ.can_buy(-1), "a negative price is invalid")
	assert_false(econ.buy(&"cheap", -1), "a negative price never credits scrap")
	assert_eq(econ.scrap, 0, "negative prices never make scrap negative")

	var refund := econ.refund(&"pulse_rounds")
	assert_eq(refund, floori(float(price) * ScrapEconomy.REFUND_RATE),
		"refund pays the refund rate of the purchase price")
	assert_eq(econ.scrap, refund, "the refund lands in the wallet")
	assert_false(econ.owns(&"pulse_rounds"), "a refunded id is no longer owned")
	assert_eq(econ.refund(&"pulse_rounds"), 0, "refunding an unknown id pays nothing")
	assert_eq(econ.scrap, refund, "an unknown refund does not change scrap")


func test_interest_is_capped() -> void:
	var econ := ScrapEconomy.new()
	econ.scrap = 100
	assert_eq(econ.interest(0.1, 15), 10, "interest pays the rate on the wallet")
	assert_eq(econ.scrap, 110, "paid interest is added to the wallet")
	assert_eq(econ.interest(0.1, 5), 5, "interest is clamped to the cap")
	assert_eq(econ.scrap, 115, "capped interest is added to the wallet")
	assert_eq(econ.interest(0.0, 10), 0, "a zero rate pays nothing")
	assert_eq(econ.interest(-0.5, 10), 0, "a negative rate pays nothing")

	var broke := ScrapEconomy.new()
	assert_eq(broke.interest(0.5, 10), 0, "an empty wallet earns no interest")
	assert_eq(broke.scrap, 0, "a refused interest payment leaves scrap at zero")
	assert_eq(broke.interest(0.5, 0), 0, "a zero cap pays nothing")


func test_state_round_trip() -> void:
	var econ := ScrapEconomy.new()
	econ.earn(90, "sector_clear")
	econ.earn(10, "capsule")
	var price := econ.price_for("uncommon", 2)
	assert_true(econ.buy(&"swarm_pods", price), "buying an affordable id succeeds")
	econ.scrap = 1000
	econ.pay_reroll()
	econ.pay_reroll()
	econ.new_shop()

	var data := econ.to_dict()
	assert_eq(int(data["scrap"]), econ.scrap, "the snapshot records scrap")
	assert_eq(int(data["rerolls_used"]), 0, "the snapshot records rerolls after new_shop")
	assert_eq((data["owned_ids"] as Array).size(), 1, "the snapshot records owned ids")

	var restored := ScrapEconomy.new()
	restored.from_dict(data)
	assert_eq(restored.to_dict(), data, "a round trip restores identical state")
	assert_true(restored.owns(&"swarm_pods"), "the restored economy owns the bought id")
	assert_eq(restored.refund(&"swarm_pods"), floori(float(price) * ScrapEconomy.REFUND_RATE),
		"the restored economy remembers what was paid for a refund")

	var blank := ScrapEconomy.new()
	blank.scrap = 50
	blank.owned_ids.append(&"stale")
	blank.from_dict({})
	assert_eq(blank.scrap, 0, "an empty snapshot resets scrap")
	assert_true(blank.owned_ids.is_empty(), "an empty snapshot clears owned ids")
	assert_eq(blank.reroll_cost(), ScrapEconomy.REROLL_BASE_COST,
		"an empty snapshot resets reroll escalation")
