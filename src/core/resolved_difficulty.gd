class_name ResolvedDifficulty
extends RefCounted

const MAX_SPAWN_RATE := 2.25
const MAX_ENEMY_HP := 1.35
const MAX_BULLET_SPEED := 2.50
const MAX_FIRE_RATE := 1.50
const MAX_DAMAGE_TAKEN := 1.15
const MAX_INVULNERABILITY := 1.80
const MAX_TELEGRAPH_SCALE := 1.40
const MAX_TELEGRAPH_BIAS := 0.20
const MAX_DROP_BONUS := 1.0
const MAX_GAME_SPEED := 1.0

const MIN_MULTIPLIER := 0.0
const MIN_TELEGRAPH_BIAS := -1.0
const MIN_DROP_BONUS := -1.0
const MIN_GAME_SPEED := 0.5

const PRESSURE_MAX := 8
const PRESSURE_BULLET_SPEED := 1.12
const PRESSURE_DROP_BONUS := -0.08

const CHANNELS: Array[String] = [
	"spawn_rate",
	"enemy_hp",
	"bullet_speed",
	"fire_rate",
	"damage_taken",
	"invulnerability",
	"telegraph_scale",
	"telegraph_bias",
	"drops",
	"game_speed",
]
const ADDITIVE_CHANNELS: Array[String] = ["drops", "telegraph_bias"]
const CHANNEL_CAPS: Dictionary = {
	"spawn_rate": MAX_SPAWN_RATE,
	"enemy_hp": MAX_ENEMY_HP,
	"bullet_speed": MAX_BULLET_SPEED,
	"fire_rate": MAX_FIRE_RATE,
	"damage_taken": MAX_DAMAGE_TAKEN,
	"invulnerability": MAX_INVULNERABILITY,
	"telegraph_scale": MAX_TELEGRAPH_SCALE,
	"telegraph_bias": MAX_TELEGRAPH_BIAS,
	"drops": MAX_DROP_BONUS,
	"game_speed": MAX_GAME_SPEED,
}
const CHANNEL_MINIMUMS: Dictionary = {
	"spawn_rate": MIN_MULTIPLIER,
	"enemy_hp": MIN_MULTIPLIER,
	"bullet_speed": MIN_MULTIPLIER,
	"fire_rate": MIN_MULTIPLIER,
	"damage_taken": MIN_MULTIPLIER,
	"invulnerability": MIN_MULTIPLIER,
	"telegraph_scale": MIN_MULTIPLIER,
	"telegraph_bias": MIN_TELEGRAPH_BIAS,
	"drops": MIN_DROP_BONUS,
	"game_speed": MIN_GAME_SPEED,
}


static func resolve(inputs: Dictionary) -> Dictionary:
	var authored := _as_dictionary(inputs.get("authored_sector", {}))
	var accessibility := _as_dictionary(inputs.get("accessibility", {}))
	var overrides := _as_dictionary(accessibility.get("overrides", {}))
	var flags := _as_dictionary(inputs.get("flags", {}))
	var fixed_lock := bool(inputs.get("fixed_lock", flags.get("fixed_lock", false))) \
		or bool(accessibility.get("steady_difficulty", false))
	var daily := bool(inputs.get("daily", flags.get("daily", false)))
	var dynamic := bool(accessibility.get("dynamic_difficulty", false)) \
		and not fixed_lock and not daily
	var encounter := clampf(float(inputs.get("encounter_intensity", 0.0)), 0.0, 1.0)
	var performance_delta := _performance_delta(inputs.get("recent_performance", 0.0)) \
		if dynamic else 0.0
	var intensity := clampf(encounter + performance_delta, 0.0, 1.0) if dynamic else 0.0
	var level := DifficultyLevel.clamp_id(int(inputs.get("selected_level", DifficultyLevel.DEFAULT)))
	var level_values := _level_values(level)
	var pressure_values := _pressure_values(inputs.get("pressure", 0), daily)
	var build_values := _build_values(float(inputs.get("build_power", 1.0)))
	var performance_values := _performance_values(intensity)
	var profile: Dictionary = {
		"selected_level": level,
		"performance_adapted": dynamic,
		"performance_intensity": intensity,
		"caps": CHANNEL_CAPS.duplicate(),
		"minimums": CHANNEL_MINIMUMS.duplicate(),
	}
	var breakdown: Dictionary = {}
	for channel in CHANNELS:
		var additive := channel in ADDITIVE_CHANNELS
		var base := _number(authored, channel, _identity(channel))
		var level_value := float(level_values[channel])
		var pressure_value := float(pressure_values[channel])
		var build_value := float(build_values[channel])
		var performance_value := float(performance_values[channel])
		var subtotal := base + level_value + pressure_value + performance_value \
			if additive else base * level_value * pressure_value * build_value * performance_value
		var has_override := accessibility.has(channel) or overrides.has(channel)
		var override_value := _number(overrides, channel, _number(accessibility, channel, subtotal))
		var minimum := float(CHANNEL_MINIMUMS[channel])
		var cap := float(CHANNEL_CAPS[channel])
		var final := clampf(override_value, minimum, cap)
		profile[channel] = final
		breakdown[channel] = {
			"combine": "add" if additive else "multiply",
			"authored_sector": base,
			"selected_level": level_value,
			"pressure": pressure_value,
			"build_power": build_value,
			"encounter_intensity": encounter if dynamic else 0.0,
			"performance_delta": performance_delta,
			"recent_performance": performance_value,
			"subtotal": subtotal,
			"accessibility_override": has_override,
			"accessibility_value": override_value,
			"minimum": minimum,
			"cap": cap,
			"final": final,
		}
	profile["breakdown"] = breakdown
	return profile


static func _level_values(level: int) -> Dictionary:
	return {
		"spawn_rate": DifficultyLevel.fire_rate(level),
		"enemy_hp": 1.0,
		"bullet_speed": DifficultyLevel.bullet_speed(level),
		"fire_rate": DifficultyLevel.fire_rate(level),
		"damage_taken": DifficultyLevel.damage_taken(level),
		"invulnerability": DifficultyLevel.invuln_scale(level),
		"telegraph_scale": DifficultyLevel.telegraph_scale(level),
		"telegraph_bias": DifficultyLevel.telegraph_bias(level),
		"drops": 0.0,
		"game_speed": 1.0,
	}


static func _build_values(offense: float) -> Dictionary:
	var hp := OverkillHeat.hp_scale(offense)
	var spawn := OverkillHeat.spawn_scale(hp)
	var values := _identity_values()
	values["enemy_hp"] = hp
	values["spawn_rate"] = spawn
	return values


static func _performance_values(intensity: float) -> Dictionary:
	var values := _identity_values()
	values["spawn_rate"] = lerpf(DifficultyDirector.SPAWN_RATE_MIN,
		DifficultyDirector.SPAWN_RATE_MAX, intensity)
	values["bullet_speed"] = lerpf(DifficultyDirector.BULLET_SPEED_MIN,
		DifficultyDirector.BULLET_SPEED_MAX, intensity)
	values["drops"] = lerpf(DifficultyDirector.DROP_BONUS_MIN,
		DifficultyDirector.DROP_BONUS_MAX, intensity)
	return values


static func _pressure_values(value: Variant, daily: bool) -> Dictionary:
	var values := _identity_values()
	if daily:
		return values
	if value is Dictionary:
		var source := value as Dictionary
		for channel in CHANNELS:
			values[channel] = _number(source, channel, _identity(channel))
		if source.has("bullet_speed_mult") and not source.has("bullet_speed"):
			values["bullet_speed"] = float(source["bullet_speed_mult"])
		if source.has("capsule_drop_bonus") and not source.has("drops"):
			values["drops"] = float(source["capsule_drop_bonus"])
		return values
	var pressure := clampi(int(value), 0, PRESSURE_MAX)
	if pressure >= 1:
		values["bullet_speed"] = PRESSURE_BULLET_SPEED
	if pressure >= 3:
		values["drops"] = PRESSURE_DROP_BONUS
	return values


static func _identity_values() -> Dictionary:
	var values: Dictionary = {}
	for channel in CHANNELS:
		values[channel] = _identity(channel)
	return values


static func _identity(channel: String) -> float:
	return 0.0 if channel in ADDITIVE_CHANNELS else 1.0


static func _number(source: Dictionary, key: String, fallback: float) -> float:
	return float(source.get(key, fallback))


static func _as_dictionary(value: Variant) -> Dictionary:
	if value is Dictionary:
		return value as Dictionary
	return {}


static func _performance_delta(value: Variant) -> float:
	if value is Dictionary:
		var source := value as Dictionary
		return float(source.get("intensity_delta", 0.0))
	return float(value)
