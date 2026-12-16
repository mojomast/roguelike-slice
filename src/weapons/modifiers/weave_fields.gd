class_name WeaveFields
extends RefCounted
## Finite, non-proccing secondary areas. The caller supplies its native position
## and damage authority. No target handles survive a pulse.

const PULSES := 3
const PERIOD := 0.1
var _pending: Array[Dictionary] = []


func clear() -> void:
	_pending.clear()


func has_pending() -> bool:
	return not _pending.is_empty()


func schedule(plan: Dictionary, at: Variant, radius: float, amount: float,
		excess: bool = false, look: Dictionary = {}) -> bool:
	var expected := &"excess_to_delayed" if excess else &"explosions_to_fields"
	if plan.get("transformation") != expected or amount <= 0.0:
		return false
	if _pending.size() >= LayerBalance.MAX_PROJECTILES:
		return false
	var count := 1 if excess else PULSES
	_pending.append({"at": at, "radius": radius, "amount": amount / count,
		"plan": plan, "look": look, "count": count, "wait": PERIOD})
	return true


func tick(dt: float, pulse: Callable) -> void:
	var i := 0
	while i < _pending.size():
		var field := _pending[i]
		field.wait -= dt
		if float(field.wait) <= 0.000001 and pulse.call(field):
			field.count -= 1
			field.wait += PERIOD
			if field.count == 0:
				_pending.remove_at(i)
				continue
		i += 1
