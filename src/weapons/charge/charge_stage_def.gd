class_name ChargeStageDef
extends Resource

@export var thresholds_s: PackedFloat32Array = PackedFloat32Array([0.25, 0.7, 1.4])
@export var overload_enabled: bool = true
@export var perfect_release_window_s: float = 0.12
@export var overhold_decay_stage: int = 2
@export var overhold_heat_per_s: float = 0.15
@export var overhold_heat_cap: float = 0.45
@export var damage_mult: PackedFloat32Array = PackedFloat32Array([1.0, 1.6, 2.6, 4.2])
@export var projectile_mult: PackedInt32Array = PackedInt32Array([1, 1, 3, 4])
@export var pierce_add: PackedInt32Array = PackedInt32Array([0, 0, 1, 2])
@export var radius_mult: PackedFloat32Array = PackedFloat32Array([1.0, 1.15, 1.4, 1.8])
@export var heat_cost: PackedFloat32Array = PackedFloat32Array([0.0, 0.1, 0.3, 0.45])
@export var ready_signal: bool = true


func stage_count() -> int:
	return maxi(1, thresholds_s.size() + 1)


func overload_stage() -> int:
	if overload_enabled and not thresholds_s.is_empty():
		return thresholds_s.size()
	return -1


func normal_top_stage() -> int:
	if overload_stage() >= 0:
		return maxi(0, stage_count() - 2)
	return stage_count() - 1


func decay_stage() -> int:
	return clampi(overhold_decay_stage, 0, normal_top_stage())


func last_threshold_s() -> float:
	if thresholds_s.is_empty():
		return 0.0
	return thresholds_s[thresholds_s.size() - 1]


func perfect_window_end_s() -> float:
	return last_threshold_s() + maxf(0.0, perfect_release_window_s)


func values_for(stage: int) -> Dictionary:
	var index := clampi(stage, 0, stage_count() - 1)
	return {
		"damage_mult": _float_at(damage_mult, index, 1.0),
		"projectile_mult": maxi(1, _int_at(projectile_mult, index, 1)),
		"pierce_add": maxi(0, _int_at(pierce_add, index, 0)),
		"radius_mult": maxf(0.0, _float_at(radius_mult, index, 1.0)),
		"heat_cost": maxf(0.0, _float_at(heat_cost, index, 0.0)),
	}


func validate() -> Array[String]:
	var errors: Array[String] = []
	var previous := 0.0
	for i in thresholds_s.size():
		var threshold := thresholds_s[i]
		if threshold < 0.0 or (i > 0 and threshold <= previous):
			errors.append("thresholds_s must be non-negative and strictly increasing")
		previous = threshold
	if perfect_release_window_s < 0.0:
		errors.append("perfect_release_window_s cannot be negative")
	if overhold_heat_per_s < 0.0 or overhold_heat_cap < 0.0:
		errors.append("overhold heat values cannot be negative")
	if overhold_decay_stage < 0 or overhold_decay_stage > normal_top_stage():
		errors.append("overhold_decay_stage must name a non-overload stage")
	return errors


static func _float_at(values: PackedFloat32Array, index: int, fallback: float) -> float:
	if index < 0 or index >= values.size():
		return fallback
	return values[index]


static func _int_at(values: PackedInt32Array, index: int, fallback: int) -> int:
	if index < 0 or index >= values.size():
		return fallback
	return values[index]
