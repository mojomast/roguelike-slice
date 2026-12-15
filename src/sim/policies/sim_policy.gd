class_name SimPolicy
extends RefCounted

const WEAPON_TAG_SCORE := 10.0
const POWER_TAG_SCORE := 2.0
const DEFAULT_SLOT := 0


func pick_upgrade(offer: Array, rack: WeaponRack) -> Dictionary:
	return {
		"def": autoplay_pick(offer),
		"slot": rack.active if rack != null else DEFAULT_SLOT,
	}


func wants_swap(_state: Dictionary) -> bool:
	return false


static func autoplay_pick(offer: Array) -> UpgradeDef:
	var typed_offer: Array[UpgradeDef] = []
	for item: Variant in offer:
		if item is UpgradeDef:
			typed_offer.append(item as UpgradeDef)
	return RunFlowHelpers.autoplay_pick(typed_offer)


static func autoplay_score(def: UpgradeDef) -> float:
	return float(def.rarity) \
		+ (WEAPON_TAG_SCORE if "weapon" in def.tags else 0.0) \
		+ (POWER_TAG_SCORE if "power" in def.tags else 0.0)


class BaselinePolicy extends SimPolicy:

	func pick_upgrade(offer: Array, rack: WeaponRack) -> Dictionary:
		return super.pick_upgrade(offer, rack)


	func wants_swap(state: Dictionary) -> bool:
		return super.wants_swap(state)
