class_name DualWeaponPolicy
extends SimPolicy

const BOSS_SLOT := 0
const CROWD_SLOT := 1
const CROWD_ENEMY_COUNT := 3
const MATCHING_WEAPON_SCORE := 30.0
const OPPOSITE_WEAPON_SCORE := -12.0
const DUPLICATE_OTHER_SLOT_SCORE := -100.0
const SHARED_WEAPON_RULE_SCORE := -6.0
const WEAPON_RULE_KEYS: Array[String] = [
	"shot_weapon", "double_weapon", "laser_weapon", "missile_weapon",
]
const BOSS_WEAPON_KINDS: Array[int] = [WeaponDef.Kind.BEAM, WeaponDef.Kind.RAIL]
const CROWD_WEAPON_KINDS: Array[int] = [
	WeaponDef.Kind.CHAIN, WeaponDef.Kind.MISSILE, WeaponDef.Kind.RIPPLE,
]
const BOSS_MULTIPLIER_WEIGHTS: Dictionary = {
	"damage_mult": 12.0,
	"fire_rate_mult": 8.0,
	"fusion_potency": 8.0,
}
const BOSS_ADDITIVE_WEIGHTS: Dictionary = {
	"spin_up_max": 4.0,
}
const CROWD_MULTIPLIER_WEIGHTS: Dictionary = {
	"laser_width_mult": 8.0,
}
const CROWD_ADDITIVE_WEIGHTS: Dictionary = {
	"max_options": 4.0,
	"missile_count": 3.0,
	"shot_bounces": 2.0,
	"fusion_recursion": 4.0,
	"cancel_on_kill_radius": 0.05,
}


func pick_upgrade(offer: Array, rack: WeaponRack) -> Dictionary:
	if rack == null:
		return super.pick_upgrade(offer, rack)
	var slot := _next_draft_slot(rack)
	var best: UpgradeDef = null
	var best_score := -INF
	for item: Variant in offer:
		if not item is UpgradeDef:
			continue
		var def := item as UpgradeDef
		if not def.stackable and rack.slots[slot].upgrade_ids.has(def.id):
			continue
		var score := SimPolicy.autoplay_score(def) + _role_score(def, slot)
		var other := rack.slots[1 - slot] as WeaponBuild
		if not def.stackable and other.upgrade_ids.has(def.id):
			score += DUPLICATE_OTHER_SLOT_SCORE
		score += _shared_weapon_rule_score(def, other)
		if score > best_score:
			best_score = score
			best = def
	return {"def": best, "slot": slot}


func wants_swap(state: Dictionary) -> bool:
	var rack := state.get("rack") as WeaponRack
	if rack == null or not rack.can_swap():
		return false
	var target := desired_slot(state, rack.active)
	if target == rack.active or target < 0 or target >= rack.slots.size():
		return false
	return not rack.slots[target].upgrades.is_empty()


func try_swap(state: Dictionary) -> bool:
	var rack := state.get("rack") as WeaponRack
	var core := state.get("core") as FusionCore
	if rack == null or core == null or not wants_swap(state):
		return false
	return rack.commit_swap(core, String(state.get("weave_summary", "")))


func desired_slot(state: Dictionary, fallback: int = BOSS_SLOT) -> int:
	if bool(state.get("boss_active", false)):
		return BOSS_SLOT
	if int(state.get("enemy_count", 0)) >= CROWD_ENEMY_COUNT:
		return CROWD_SLOT
	return fallback


static func swap_state(rack: WeaponRack, core: FusionCore, time: float,
		boss_active: bool, enemy_count: int, weave_summary: String = "") -> Dictionary:
	return {
		"rack": rack,
		"core": core,
		"time": time,
		"boss_active": boss_active,
		"enemy_count": enemy_count,
		"weave_summary": weave_summary,
	}


func _next_draft_slot(rack: WeaponRack) -> int:
	var boss_count := rack.slots[BOSS_SLOT].upgrades.size()
	var crowd_count := rack.slots[CROWD_SLOT].upgrades.size()
	return BOSS_SLOT if boss_count <= crowd_count else CROWD_SLOT


func _role_score(def: UpgradeDef, slot: int) -> float:
	var score := 0.0
	var multipliers: Dictionary = BOSS_MULTIPLIER_WEIGHTS if slot == BOSS_SLOT else CROWD_MULTIPLIER_WEIGHTS
	var additives: Dictionary = BOSS_ADDITIVE_WEIGHTS if slot == BOSS_SLOT else CROWD_ADDITIVE_WEIGHTS
	for key_value: Variant in multipliers:
		var key := String(key_value)
		if def.effects.has(key):
			score += (float(def.effects[key]) - 1.0) * float(multipliers[key])
	for key_value: Variant in additives:
		var key := String(key_value)
		if def.effects.has(key):
			score += float(def.effects[key]) * float(additives[key])
	for key: String in WEAPON_RULE_KEYS:
		if not def.effects.has(key):
			continue
		var weapon := WeaponLibrary.get_weapon(StringName(String(def.effects[key])))
		if weapon == null:
			continue
		var matching: Array[int] = BOSS_WEAPON_KINDS if slot == BOSS_SLOT else CROWD_WEAPON_KINDS
		var opposite: Array[int] = CROWD_WEAPON_KINDS if slot == BOSS_SLOT else BOSS_WEAPON_KINDS
		if matching.has(weapon.kind):
			score += MATCHING_WEAPON_SCORE
		elif opposite.has(weapon.kind):
			score += OPPOSITE_WEAPON_SCORE
	return score


func _shared_weapon_rule_score(def: UpgradeDef, other: WeaponBuild) -> float:
	var score := 0.0
	for key: String in WEAPON_RULE_KEYS:
		if not def.effects.has(key):
			continue
		for installed: UpgradeDef in other.upgrades:
			if installed.effects.has(key):
				score += SHARED_WEAPON_RULE_SCORE
				break
	return score
