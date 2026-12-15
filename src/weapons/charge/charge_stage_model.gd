class_name ChargeStageModel
extends RefCounted

enum Mode {
	AUTO_FIRE,
	MANUAL,
}

const TIME_EPSILON_S := 0.000001

var definition: ChargeStageDef
var mode: Mode = Mode.AUTO_FIRE
var stage_changed := false
var release_count := 0
var cancel_count := 0
var last_cancel_reason: StringName = &""

var _charging := false
var _held_s := 0.0
var _stage := 0
var _overhold_heat := 0.0


func _init(p_definition: ChargeStageDef = null, p_mode: Mode = Mode.AUTO_FIRE) -> void:
	configure(p_definition if p_definition != null else ChargeStageDef.new(), p_mode)


func configure(p_definition: ChargeStageDef, p_mode: Mode = Mode.AUTO_FIRE) -> void:
	definition = p_definition if p_definition != null else ChargeStageDef.new()
	mode = p_mode
	_reset_hold()
	last_cancel_reason = &""


func should_charge(fire_held: bool, charge_held: bool) -> bool:
	return charge_held if mode == Mode.AUTO_FIRE else fire_held


func tier_zero_auto_fire() -> bool:
	return mode == Mode.AUTO_FIRE


func hold(dt: float, fire_held: bool = true, charge_held: bool = true) -> Array[Dictionary]:
	var events: Array[Dictionary] = []
	stage_changed = false
	if dt <= 0.0 or not should_charge(fire_held, charge_held):
		return events
	var previous := _stage
	_charging = true
	_held_s += dt
	_stage = _stage_at(_held_s)
	_overhold_heat = _heat_from_overhold()
	stage_changed = _stage != previous
	if stage_changed and definition.ready_signal:
		events.append({
			"type": &"stage_changed",
			"stage": _stage,
			"previous_stage": previous,
			"perfect": is_perfect(),
			"overheld": is_overheld(),
		})
	return events


func release() -> Dictionary:
	var released := _charging
	var payload := _payload(released)
	if released:
		release_count += 1
		last_cancel_reason = &""
	_reset_hold()
	return payload


func cancel(reason: StringName) -> Dictionary:
	var cancelled := _charging
	var previous := _stage
	if cancelled:
		cancel_count += 1
	last_cancel_reason = reason
	_reset_hold()
	return {
		"type": &"charge_cancelled",
		"cancelled": cancelled,
		"reason": reason,
		"stage": previous,
	}


func is_charging() -> bool:
	return _charging


func current_stage() -> int:
	return _stage


func held_time() -> float:
	return _held_s


func is_perfect() -> bool:
	if not _charging or definition.overload_stage() < 0:
		return false
	return _held_s + TIME_EPSILON_S >= definition.last_threshold_s() \
		and _held_s <= definition.perfect_window_end_s() + TIME_EPSILON_S


func is_overheld() -> bool:
	return _charging and definition.overload_stage() >= 0 \
		and _held_s > definition.perfect_window_end_s() + TIME_EPSILON_S


func overhold_heat() -> float:
	return _overhold_heat


func _stage_at(held_s: float) -> int:
	if is_overheld():
		return definition.decay_stage()
	var stage := 0
	for i in definition.thresholds_s.size():
		if held_s + TIME_EPSILON_S >= definition.thresholds_s[i]:
			stage = i + 1
	return stage


func _heat_from_overhold() -> float:
	if not is_overheld():
		return 0.0
	var extra_s := _held_s - definition.perfect_window_end_s()
	return clampf(extra_s * definition.overhold_heat_per_s, 0.0, definition.overhold_heat_cap)


func _payload(released: bool) -> Dictionary:
	var stage := _stage if released else 0
	var values := definition.values_for(stage)
	var penalty := _overhold_heat if released else 0.0
	var damage := float(values["damage_mult"])
	return {
		"released": released,
		"fire": released and (mode == Mode.MANUAL or stage > 0),
		"stage": stage,
		"perfect": released and is_perfect(),
		"overheld": released and is_overheld(),
		"power": damage,
		"damage_mult": damage,
		"projectile_mult": int(values["projectile_mult"]),
		"pierce_add": int(values["pierce_add"]),
		"radius_mult": float(values["radius_mult"]),
		"heat_cost": float(values["heat_cost"]) + penalty,
		"overhold_heat": penalty,
		"charge_s": _held_s if released else 0.0,
		"auto_fire_tier_zero": tier_zero_auto_fire(),
		"mults": {
			"damage": damage,
			"projectile": int(values["projectile_mult"]),
			"pierce": int(values["pierce_add"]),
			"radius": float(values["radius_mult"]),
		},
	}


func _reset_hold() -> void:
	_charging = false
	_held_s = 0.0
	_stage = 0
	_overhold_heat = 0.0
	stage_changed = false
