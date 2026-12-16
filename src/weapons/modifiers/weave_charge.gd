class_name WeaveCharge
extends RefCounted
## One bank per launch slot shared across perspectives. A replaced plan cannot
## inherit the previous build's energy or be charged by its in-flight shots.

const PULSE_INTERVAL := 0.1
var _banks: Dictionary = {}


func clear() -> void:
	_banks.clear()


func _bank(plan: Dictionary) -> Dictionary:
	var slot := int(plan.slot)
	if not _banks.has(slot) or not is_same(_banks[slot].plan, plan):
		_banks[slot] = {"plan": plan, "energy": 0.0, "elapsed": 0.0,
			"tick": -1, "reflections": {}}
	return _banks[slot]


func beam_dt(plan: Dictionary, dt: float) -> float:
	if plan.get("transformation") != &"beam_to_pulses":
		return dt
	var bank := _bank(plan)
	bank.elapsed += dt
	if float(bank.elapsed) + 0.000001 < PULSE_INTERVAL:
		return 0.0
	var elapsed := float(bank.elapsed)
	bank.elapsed = 0.0
	return elapsed


func reflect(plan: Dictionary, fact: Dictionary) -> bool:
	if plan.get("transformation") != &"reflect_to_charge" or not fact.get("perfect", false) \
			or not fact.get("hostile", false) or not fact.has("id") or not fact.has("tick"):
		return false
	var bank := _bank(plan)
	if bank.tick != fact.tick:
		bank.reflections.clear()
		bank.tick = fact.tick
	if not bank.reflections.has(fact.id):
		bank.reflections[fact.id] = true
		bank.energy = 1.0
	return true


func travel(plan: Dictionary, distance: float) -> void:
	if plan.get("transformation") != &"movement_to_energy":
		return
	var bank: Dictionary = _banks.get(plan.slot, {})
	if not bank.is_empty() and is_same(bank.plan, plan):
		# A complete volley travelling its full authored range fills one bank.
		var reach := maxf(1.0, float(plan.speed) * float(plan.life) * int(plan.count))
		bank.energy = minf(1.0, float(bank.energy) + distance / reach)


## Called only once the first pool row has been secured.
func spend(plan: Dictionary) -> float:
	if plan.get("transformation") not in [&"movement_to_energy", &"reflect_to_charge"]:
		return 1.0
	var bank := _bank(plan)
	var energy := float(bank.energy)
	bank.energy = 0.0
	return 1.0 + energy
