class_name DifficultyProfileProbe
extends RefCounted

const IDENTITY_TOLERANCE := 0.000001


class ProfileContext extends WorldContext:
	var resolved_difficulty: Dictionary = {}


static func build_inputs(selected_level: int, dynamic_difficulty: bool, steady_difficulty: bool,
		encounter_intensity: float, build_power: float, daily: bool) -> Dictionary:
	return {
		"selected_level": selected_level,
		"build_power": build_power,
		"encounter_intensity": encounter_intensity,
		"recent_performance": 0.0,
		"accessibility": {
			"dynamic_difficulty": dynamic_difficulty,
			"steady_difficulty": steady_difficulty,
		},
		"fixed_lock": steady_difficulty,
		"daily": daily,
	}


static func preserve_legacy_caps(profile: Dictionary, legacy_values: Dictionary) -> void:
	for channel: String in legacy_values:
		var current := float(legacy_values[channel])
		var breakdown: Dictionary = profile["breakdown"][channel]
		var minimum := float(breakdown["minimum"])
		var cap := float(breakdown["cap"])
		var clamped := clampf(current, minimum, cap)
		var capped := float(profile[channel])
		if absf(current - clamped) <= IDENTITY_TOLERANCE \
				or absf(capped - clamped) > IDENTITY_TOLERANCE:
			continue
		breakdown["capped_preview"] = capped
		breakdown["final"] = current
		profile[channel] = current
