class_name ShopInventory
extends RefCounted
## Between-sector shop stock model. Standalone: it takes an item pool as an
## argument instead of reading game content, so a run, a save file or a test can
## drive it with the same data-driven contract.
##
## An item is a Dictionary shaped {"id": String, "base_price": int,
## "weight": float, "tags": Array}. The model never mutates the pool it is
## given; generated stock entries are copies with a resolved "price".

const SLOTS: int = 4
const REROLL_BASE_COST: int = 5
const REROLL_STEP: int = 2
const PRICE_PER_DEPTH: float = 1.25
const MAX_DISCOUNT: float = 0.9
const MIN_PRICE: int = 1
const DEFAULT_WEIGHT: float = 1.0

## Depth the current stock was rolled at. purchase() prices against it.
var depth: int = 0
## Fraction knocked off every price, clamped to [0, MAX_DISCOUNT] by price_of().
var discount: float = 0.0

var _stock: Array = []
var _pool: Array = []
var _slots: int = SLOTS
var _rerolls_used: int = 0


## Rolls a fresh stock of up to `slots` distinct ids from `pool`.
func generate(rng: RandomNumberGenerator, pool: Array, p_depth: int,
		slots: int = SLOTS) -> Array:
	_pool = pool.duplicate(true)
	depth = p_depth
	_slots = maxi(slots, 0)
	_stock = _roll(rng)
	return stock()


## Builds new stock from the last pool, depth and slot count after paying the
## current reroll cost. A failed reroll leaves the stock and the cost untouched.
func reroll(rng: RandomNumberGenerator, pool: Array, p_depth: int,
		wallet: int) -> Dictionary:
	var cost := reroll_cost()
	if wallet < cost:
		return {"ok": false, "wallet": wallet}
	_rerolls_used += 1
	_pool = pool.duplicate(true)
	depth = p_depth
	_stock = _roll(rng)
	return {"ok": true, "wallet": wallet - cost}


## Current cost of the next reroll. Rises by REROLL_STEP per use this visit.
func reroll_cost() -> int:
	return REROLL_BASE_COST + REROLL_STEP * _rerolls_used


## Starts a new shop visit: clears stock and resets the reroll cost.
func new_visit() -> void:
	_rerolls_used = 0
	_stock.clear()
	depth = 0


## Buys the stock entry with `id`. A missing id or too small a wallet is a
## no-op that returns ok=false and the wallet unchanged.
func purchase(id: Variant, wallet: int) -> Dictionary:
	var index := _index_of(id)
	if index < 0:
		return {"ok": false, "wallet": wallet}
	var entry: Dictionary = _stock[index]
	var price := price_of(entry, depth, discount)
	if wallet < price:
		return {"ok": false, "wallet": wallet}
	_stock.remove_at(index)
	return {"ok": true, "wallet": wallet - price}


## Copies the current stock so callers cannot mutate the shop's internal list.
func stock() -> Array:
	return _stock.duplicate(true)


func has_id(id: Variant) -> bool:
	return _index_of(id) >= 0


## Price of one pool item at a depth with a fractional discount. The result is
## at least MIN_PRICE so a shop never gives stock away for free.
static func price_of(item: Dictionary, p_depth: int, p_discount: float) -> int:
	var base := maxi(int(item.get("base_price", MIN_PRICE)), MIN_PRICE)
	var depth_multiplier := 1.0 + PRICE_PER_DEPTH * float(maxi(p_depth - 1, 0))
	var applied_discount := clampf(p_discount, 0.0, MAX_DISCOUNT)
	var raw := float(base) * depth_multiplier * (1.0 - applied_discount)
	return maxi(MIN_PRICE, int(roundf(raw)))


func to_dict() -> Dictionary:
	return {
		"depth": depth,
		"discount": discount,
		"slots": _slots,
		"rerolls_used": _rerolls_used,
		"stock": _stock.duplicate(true),
		"pool": _pool.duplicate(true),
	}


static func from_dict(data: Dictionary) -> ShopInventory:
	var shop := ShopInventory.new()
	shop.depth = int(data.get("depth", 0))
	shop.discount = float(data.get("discount", 0.0))
	shop._slots = int(data.get("slots", SLOTS))
	shop._rerolls_used = int(data.get("rerolls_used", 0))
	var stock_data: Variant = data.get("stock", [])
	if stock_data is Array:
		var stock_array: Array = stock_data
		shop._stock = stock_array.duplicate(true)
	var pool_data: Variant = data.get("pool", [])
	if pool_data is Array:
		var pool_array: Array = pool_data
		shop._pool = pool_array.duplicate(true)
	return shop


func _roll(rng: RandomNumberGenerator) -> Array:
	var available: Array = []
	var seen_ids := {}
	for item in _pool:
		if not (item is Dictionary):
			continue
		var entry: Dictionary = item
		var id := String(entry.get("id", ""))
		if id.is_empty() or seen_ids.has(id):
			continue
		seen_ids[id] = true
		available.append(entry.duplicate(true))

	var picked: Array = []
	var wanted := mini(_slots, available.size())
	while picked.size() < wanted:
		var index := _weighted_index(rng, available)
		if index < 0:
			break
		var chosen: Dictionary = available[index]
		chosen["price"] = price_of(chosen, depth, discount)
		picked.append(chosen)
		available.remove_at(index)
	return picked


func _weighted_index(rng: RandomNumberGenerator, items: Array) -> int:
	if items.is_empty():
		return -1
	var total := 0.0
	for item in items:
		var entry: Dictionary = item
		total += maxf(float(entry.get("weight", DEFAULT_WEIGHT)), 0.0)
	if total <= 0.0:
		return 0
	var roll := rng.randf() * total
	for i in items.size():
		var entry: Dictionary = items[i]
		roll -= maxf(float(entry.get("weight", DEFAULT_WEIGHT)), 0.0)
		if roll < 0.0:
			return i
	return items.size() - 1


func _index_of(id: Variant) -> int:
	var wanted := String(id)
	for i in _stock.size():
		var entry: Dictionary = _stock[i]
		if String(entry.get("id", "")) == wanted:
			return i
	return -1
