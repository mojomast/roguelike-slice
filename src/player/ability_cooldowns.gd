class_name AbilityCooldowns
extends RefCounted
## Standalone cooldown and charge tracker for active abilities (dash, bomb,
## overdrive). Gameplay code owns one instance and ticks it at the fixed step;
## the tracker never reads the clock itself, so runs stay deterministic.
##
## Charges refill one at a time: a tick that crosses the cooldown grants a
## single charge and restarts the timer, so a long frame can never dump the
## whole pool back at once.

## Cooldown reduction is capped so stacked sources cannot make abilities free.
const MAX_CDR := 0.5
## Guards against a zero or negative cooldown from data.
const MIN_COOLDOWN := 0.01


class AbilityState:
	var cooldown_s: float
	var max_charges: int
	var charges: int
	var timer: float

	func _init(p_cooldown_s: float, p_max_charges: int) -> void:
		cooldown_s = p_cooldown_s
		max_charges = p_max_charges
		charges = p_max_charges
		timer = 0.0


var _states: Dictionary = {}
var _reduction := 0.0


## Registers an ability at full charges, replacing any previous definition.
func define(id: String, cooldown_s: float, max_charges: int = 1) -> void:
	if id.is_empty():
		return
	_states[id] = AbilityState.new(maxf(cooldown_s, MIN_COOLDOWN), maxi(max_charges, 1))


## Consumes one charge. Unknown ids and empty pools return false quietly.
func try_use(id: String) -> bool:
	if not _states.has(id):
		return false
	var state: AbilityState = _states[id]
	if state.charges <= 0:
		return false
	state.charges -= 1
	return true


## Advances every recharge timer. At most one charge is regained per call.
func tick(dt: float) -> void:
	if dt <= 0.0:
		return
	for id: String in _states:
		var state: AbilityState = _states[id]
		if state.charges >= state.max_charges:
			state.timer = 0.0
			continue
		state.timer += dt
		if state.timer >= _period(state.cooldown_s):
			state.charges += 1
			state.timer = 0.0


## Seconds until the next charge; 0 when full or when the id is unknown.
func remaining(id: String) -> float:
	if not _states.has(id):
		return 0.0
	var state: AbilityState = _states[id]
	if state.charges >= state.max_charges:
		return 0.0
	return maxf(0.0, _period(state.cooldown_s) - state.timer)


func charges(id: String) -> int:
	if not _states.has(id):
		return 0
	var state: AbilityState = _states[id]
	return state.charges


## Sets the shared cooldown reduction, clamped to [0, MAX_CDR].
func set_cooldown_reduction(frac: float) -> void:
	_reduction = clampf(frac, 0.0, MAX_CDR)


## Refills every defined ability.
func reset_all() -> void:
	for id: String in _states:
		var state: AbilityState = _states[id]
		state.charges = state.max_charges
		state.timer = 0.0


func to_dict() -> Dictionary:
	var abilities: Dictionary = {}
	for id: String in _states:
		var state: AbilityState = _states[id]
		abilities[id] = {
			"cooldown_s": state.cooldown_s,
			"max_charges": state.max_charges,
			"charges": state.charges,
			"timer": state.timer,
		}
	return {"reduction": _reduction, "abilities": abilities}


## Restores definitions and charge state from a to_dict() snapshot.
func from_dict(data: Dictionary) -> void:
	_states.clear()
	_reduction = clampf(float(data.get("reduction", 0.0)), 0.0, MAX_CDR)
	var abilities: Dictionary = data.get("abilities", {})
	for id_key: Variant in abilities:
		var entry: Dictionary = abilities[id_key]
		var state := AbilityState.new(
			maxf(float(entry.get("cooldown_s", MIN_COOLDOWN)), MIN_COOLDOWN),
			maxi(int(entry.get("max_charges", 1)), 1))
		state.charges = clampi(int(entry.get("charges", state.max_charges)), 0, state.max_charges)
		state.timer = maxf(float(entry.get("timer", 0.0)), 0.0)
		_states[str(id_key)] = state


func _period(base: float) -> float:
	return base * (1.0 - _reduction)
