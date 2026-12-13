extends GutTest
## SHOP-1 contract tests: ShopInventory is a standalone, deterministic between-
## sector stock model. It never reads game data or a scene tree; every test
## drives it with an explicit pool and a seeded RandomNumberGenerator.


func test_stock_is_deterministic_for_seed() -> void:
	var first := ShopInventory.new()
	var second := ShopInventory.new()
	var stock_first := first.generate(_seeded(1234), _pool(), 2, 3)
	var stock_second := second.generate(_seeded(1234), _pool(), 2, 3)

	assert_eq(stock_first.size(), 3, "generate fills every requested distinct slot")
	assert_eq(_ids(stock_first), _ids(stock_second),
		"the same seed and pool produce the same stock")

	var seen := {}
	for id in _ids(stock_first):
		assert_false(seen.has(id), "no stock id is repeated")
		seen[id] = true

	var restored := ShopInventory.from_dict(first.to_dict())
	assert_eq(_ids(restored.stock()), _ids(stock_first),
		"a to_dict/from_dict round trip preserves the stock")
	assert_eq(restored.reroll_cost(), first.reroll_cost(),
		"a round trip preserves the reroll state")


func test_prices_scale_with_depth_and_discounts() -> void:
	var item := {"id": "spread", "base_price": 10, "weight": 1.0, "tags": ["weapon"]}
	var shallow := ShopInventory.price_of(item, 1, 0.0)
	var deep := ShopInventory.price_of(item, 5, 0.0)
	assert_eq(shallow, 10, "depth one sells at the base price")
	assert_gt(deep, shallow, "deeper sectors charge more for the same item")

	var half_price := ShopInventory.price_of(item, 5, 0.5)
	assert_lt(half_price, deep, "a discount lowers the price")
	assert_eq(half_price, int(roundf(float(deep) * 0.5)),
		"a fifty percent discount halves the rounded price")
	assert_gte(ShopInventory.price_of(item, 5, 0.95), ShopInventory.MIN_PRICE,
		"prices are clamped to at least the minimum")

	var cheap := {"id": "cheap", "base_price": 1, "weight": 1.0, "tags": []}
	assert_eq(ShopInventory.price_of(cheap, 1, 0.9), ShopInventory.MIN_PRICE,
		"a tiny discounted price clamps up to the minimum")


func test_reroll_cost_increases_and_purchase_removes_item() -> void:
	var shop := ShopInventory.new()
	var rng := _seeded(7)
	shop.generate(rng, _pool(), 1, 3)

	var wallet := 100
	var first := shop.reroll(rng, _pool(), 1, wallet)
	assert_true(first["ok"], "an affordable reroll succeeds")
	var first_cost := wallet - int(first["wallet"])
	assert_eq(first_cost, ShopInventory.REROLL_BASE_COST,
		"the first reroll costs the base cost")

	var second := shop.reroll(rng, _pool(), 1, int(first["wallet"]))
	assert_true(second["ok"], "a second affordable reroll succeeds")
	var second_cost := int(first["wallet"]) - int(second["wallet"])
	assert_eq(second_cost, ShopInventory.REROLL_BASE_COST + ShopInventory.REROLL_STEP,
		"the reroll cost rises by the step on every use")

	shop.new_visit()
	var reset := shop.reroll(rng, _pool(), 1, 100)
	assert_eq(100 - int(reset["wallet"]), ShopInventory.REROLL_BASE_COST,
		"a new visit resets the reroll cost")

	var stock := shop.generate(rng, _pool(), 1, 2)
	var target: Dictionary = stock[0]
	var target_id := String(target["id"])
	var price := ShopInventory.price_of(target, 1, shop.discount)
	var purchase := shop.purchase(target_id, 100)
	assert_true(purchase["ok"], "an affordable purchase succeeds")
	assert_eq(int(purchase["wallet"]), 100 - price, "the purchase deducts the price")
	assert_false(shop.has_id(target_id), "a purchased item leaves the stock")
	assert_false(shop.purchase(target_id, 100)["ok"],
		"the same item cannot be bought twice")


func test_cannot_buy_without_funds() -> void:
	var shop := ShopInventory.new()
	var rng := _seeded(3)
	var stock := shop.generate(rng, _pool(), 3, 2)
	var target: Dictionary = stock[0]
	var target_id := String(target["id"])
	var price := ShopInventory.price_of(target, 3, shop.discount)
	assert_gt(price, ShopInventory.MIN_PRICE, "depth three stock costs more than the floor")

	var broke := shop.purchase(target_id, price - 1)
	assert_false(broke["ok"], "a wallet below the price cannot buy")
	assert_eq(int(broke["wallet"]), price - 1, "a failed purchase leaves the wallet intact")
	assert_true(shop.has_id(target_id), "a failed purchase leaves the item in stock")

	var exact := shop.purchase(target_id, price)
	assert_true(exact["ok"], "an exact-wallet purchase succeeds")
	assert_eq(int(exact["wallet"]), 0, "an exact-wallet purchase empties the wallet")

	var empty_shop := ShopInventory.new()
	empty_shop.generate(rng, _pool(), 1, 2)
	var poor_reroll := empty_shop.reroll(rng, _pool(), 1,
		ShopInventory.REROLL_BASE_COST - 1)
	assert_false(poor_reroll["ok"], "an unaffordable reroll fails")
	assert_eq(int(poor_reroll["wallet"]), ShopInventory.REROLL_BASE_COST - 1,
		"an unaffordable reroll leaves the wallet intact")


func _seeded(value: int) -> RandomNumberGenerator:
	var rng := RandomNumberGenerator.new()
	rng.seed = value
	return rng


func _pool() -> Array:
	return [
		{"id": "spread", "base_price": 10, "weight": 2.0, "tags": ["weapon"]},
		{"id": "rail", "base_price": 15, "weight": 1.0, "tags": ["weapon"]},
		{"id": "shield", "base_price": 8, "weight": 1.5, "tags": ["power"]},
		{"id": "magnet", "base_price": 6, "weight": 1.0, "tags": ["power"]},
		{"id": "missiles", "base_price": 12, "weight": 0.75, "tags": ["weapon"]},
		{"id": "bomb", "base_price": 20, "weight": 0.5, "tags": ["power"]},
	]


func _ids(stock: Array) -> Array[String]:
	var out: Array[String] = []
	for item in stock:
		var entry: Dictionary = item
		out.append(String(entry.get("id", "")))
	return out
