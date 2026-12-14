class_name ScrapEconomy
extends RefCounted
## ECON-1: between-sector scrap shop economy as pure logic. Owns the scrap
## wallet, the escalating reroll price and the ids bought this shop. No UI and
## no RunState wiring; a later ticket feeds it earnings and prices.

## Base scrap price per rarity tier. Keys are lower-case rarity names, matching
## UpgradeDef.Rarity.keys() lower-cased.
const PRICE_TABLE: Dictionary = {
	"common": 26,
	"uncommon": 69,
	"rare": 32,
}

## Per-sector price multiplier curve. Index 0 is the first sector; sectors past
## the table keep climbing by SECTOR_MULTIPLIER_STEP per sector.
const SECTOR_PRICE_MULTIPLIERS: Array[float] = [1.0, 1.3, 1.65, 2.05, 2.5]
const SECTOR_MULTIPLIER_STEP := 0.5

## Reroll starts at REROLL_BASE_COST and rises by REROLL_STEP for every reroll
## already used in the current shop.
const REROLL_BASE_COST := 4
const REROLL_STEP := 3

## Fraction of the price paid that a refund returns (rounded down).
const REFUND_RATE := 0.5

const DEFAULT_RARITY := "common"
const INTEREST_MAX_RATE := 1.0

var scrap := 0
## Player difficulty. 1 leaves earn() on the exact integer path.
var scrap_mult := 1.0
var rerolls_used := 0
var owned_ids: Array[StringName] = []

## Price actually paid per owned id, so refunds do not depend on the current
## sector or rarity table.
var _paid: Dictionary = {}
## Running total earned per reason. Kept for notes/debugging; never spent.
var _earned_by_reason: Dictionary = {}


## Adds scrap for a reason. Negative amounts never take the wallet below zero.
func earn(amount: int, reason: String = "") -> void:
	if amount > 0:
		var granted := amount
		if scrap_mult != 1.0:
			granted = maxi(0, roundi(float(amount) * scrap_mult))
		scrap += granted
		if reason != "":
			_earned_by_reason[reason] = int(_earned_by_reason.get(reason, 0)) + granted
	else:
		scrap = maxi(0, scrap + amount)


## Scrap price of a rarity tier in a sector. Unknown rarities fall back to the
## common tier so a new rarity never makes the shop free.
func price_for(rarity: String, sector: int) -> int:
	var tier := rarity.strip_edges().to_lower()
	if not PRICE_TABLE.has(tier):
		tier = DEFAULT_RARITY
	var base := int(PRICE_TABLE[tier])
	return maxi(1, roundi(float(base) * _sector_multiplier(sector)))


## Cost of the next reroll in the current shop.
func reroll_cost() -> int:
	return REROLL_BASE_COST + REROLL_STEP * rerolls_used


## Starts a fresh shop: reroll escalation resets, wallet and purchases persist.
func new_shop() -> void:
	rerolls_used = 0


## Spends one reroll and returns its price. Returns 0 and does nothing when the
## wallet cannot cover it, so a caller can retry after earning more.
func pay_reroll() -> int:
	var cost := reroll_cost()
	if not can_buy(cost):
		return 0
	scrap -= cost
	rerolls_used += 1
	return cost


func can_buy(price: int) -> bool:
	return price >= 0 and scrap >= price


## Buys an upgrade id at the given price. Refuses unaffordable prices and ids
## already owned; on success the wallet never goes negative.
func buy(id: StringName, price: int) -> bool:
	if id == &"" or owned_ids.has(id) or not can_buy(price):
		return false
	scrap -= price
	owned_ids.append(id)
	_paid[id] = price
	return true


## Sells an owned id back at REFUND_RATE of what was paid and returns the scrap
## granted. Unknown ids are a no-op that returns 0.
func refund(id: StringName) -> int:
	if not owned_ids.has(id):
		return 0
	var paid := int(_paid.get(id, 0))
	owned_ids.erase(id)
	_paid.erase(id)
	var payout := floori(float(paid) * REFUND_RATE)
	scrap += payout
	return payout


## Balatro-style end-of-shop interest: pays floor(scrap * rate), capped at cap,
## and adds it to the wallet. Returns the payout.
func interest(rate: float, cap: int) -> int:
	if scrap <= 0 or cap <= 0:
		return 0
	var safe_rate := clampf(rate, 0.0, INTEREST_MAX_RATE)
	var payout := mini(floori(float(scrap) * safe_rate), cap)
	scrap += payout
	return payout


func owns(id: StringName) -> bool:
	return owned_ids.has(id)


func earned_for(reason: String) -> int:
	return int(_earned_by_reason.get(reason, 0))


## Snapshot of the whole economy as JSON-friendly data.
func to_dict() -> Dictionary:
	var owned: Array[String] = []
	for id in owned_ids:
		owned.append(String(id))
	var paid: Dictionary = {}
	for id in _paid:
		paid[String(id)] = int(_paid[id])
	var earned: Dictionary = {}
	for reason in _earned_by_reason:
		earned[String(reason)] = int(_earned_by_reason[reason])
	return {
		"scrap": scrap,
		"rerolls_used": rerolls_used,
		"owned_ids": owned,
		"paid": paid,
		"earned_by_reason": earned,
	}


## Restores a snapshot from to_dict(). Missing or malformed keys reset to the
## empty/zero default rather than failing.
func from_dict(data: Dictionary) -> void:
	scrap = maxi(0, int(data.get("scrap", 0)))
	rerolls_used = maxi(0, int(data.get("rerolls_used", 0)))
	owned_ids.clear()
	_paid.clear()
	_earned_by_reason.clear()
	for id_any in data.get("owned_ids", []):
		owned_ids.append(StringName(String(id_any)))
	var paid_any: Dictionary = data.get("paid", {})
	for id_any in paid_any:
		_paid[StringName(String(id_any))] = int(paid_any[id_any])
	var earned_any: Dictionary = data.get("earned_by_reason", {})
	for reason_any in earned_any:
		_earned_by_reason[String(reason_any)] = int(earned_any[reason_any])


func _sector_multiplier(sector: int) -> float:
	var index := maxi(sector, 1) - 1
	if index < SECTOR_PRICE_MULTIPLIERS.size():
		return SECTOR_PRICE_MULTIPLIERS[index]
	var overflow := index - (SECTOR_PRICE_MULTIPLIERS.size() - 1)
	return SECTOR_PRICE_MULTIPLIERS[SECTOR_PRICE_MULTIPLIERS.size() - 1] \
		+ SECTOR_MULTIPLIER_STEP * float(overflow)
