class_name EncounterDirector
extends RefCounted

enum Phase { INTRO, BUILD_UP, PRESSURE, PEAK, RECOVERY, REWARD }

const PHASE_COUNT := 6
const TIME_EPSILON_S := 0.000001
const MIN_RATE := 0.000001
const PHASE_NAMES: Array[StringName] = [
	&"INTRO", &"BUILD_UP", &"PRESSURE", &"PEAK", &"RECOVERY", &"REWARD",
]

var definition: EncounterPacingDef
var fixed_lock := false
var daily := false
var phase: Phase = Phase.INTRO
var phase_time := 0.0
var clear_strength := 0.0
var dead_period := false
var safety_valve_active := false
var _empty_time := 0.0


func _init(p_definition: EncounterPacingDef = null, p_fixed_lock: bool = false,
		p_daily: bool = false) -> void:
	configure(p_definition if p_definition != null else EncounterPacingDef.new(),
		p_fixed_lock, p_daily)


func configure(p_definition: EncounterPacingDef, p_fixed_lock: bool = false,
		p_daily: bool = false) -> void:
	definition = p_definition if p_definition != null else EncounterPacingDef.new()
	fixed_lock = p_fixed_lock
	daily = p_daily
	reset()


func reset() -> void:
	phase = Phase.INTRO
	phase_time = 0.0
	clear_strength = 0.0
	dead_period = false
	safety_valve_active = false
	_empty_time = 0.0


func tick(dt: float, metrics: EncounterMetrics) -> Dictionary:
	if metrics == null:
		safety_valve_active = true
		dead_period = false
		return {
			"phase": phase,
			"intensity": _intensity(),
			"spawn_scale": 0.0,
			"allow_spawn": false,
			"reasons": ["missing_metrics"] as Array[String],
		}
	clear_strength = _clear_strength(metrics)
	_advance(maxf(dt, 0.0))
	_update_dead_period(maxf(dt, 0.0), metrics)
	var intensity := _intensity()
	var low_scale := maxf(0.0, definition.min_spawn_scale)
	var high_scale := maxf(low_scale, definition.max_spawn_scale)
	var spawn_scale := lerpf(low_scale, high_scale, intensity)
	var allow_spawn := _is_combat_phase()
	var reasons: Array[String] = []
	if fixed_lock or daily:
		reasons.append("performance_locked")
	if clear_strength > 0.0 and _is_combat_phase():
		reasons.append("fast_clear")
	if phase == Phase.RECOVERY:
		reasons.append("forced_recovery")
	if dead_period:
		reasons.append("dead_period")
	safety_valve_active = false
	var threats_exceeded := metrics.immediate_threat_count() > definition.max_immediate_threats
	var free_space_exceeded := metrics.free_movement_area_fraction < definition.min_free_movement_area
	if threats_exceeded or free_space_exceeded:
		safety_valve_active = true
		allow_spawn = false
		spawn_scale *= clampf(definition.safety_spawn_scale, 0.0, 1.0)
		reasons.append("safety_valve")
		if threats_exceeded:
			reasons.append("threat_limit")
		if free_space_exceeded:
			reasons.append("free_space_limit")
	return {
		"phase": phase,
		"intensity": intensity,
		"spawn_scale": maxf(0.0, spawn_scale),
		"allow_spawn": allow_spawn,
		"reasons": reasons,
	}


static func phase_name(value: int) -> StringName:
	return PHASE_NAMES[clampi(value, 0, PHASE_COUNT - 1)]


func _advance(dt: float) -> void:
	if dt <= 0.0:
		return
	var remaining := dt
	var transitions := 0
	while transitions < PHASE_COUNT:
		var left := maxf(0.0, _effective_duration() - phase_time)
		if remaining + TIME_EPSILON_S < left:
			phase_time += remaining
			return
		remaining = maxf(0.0, remaining - left)
		_next_phase()
		transitions += 1
		if remaining <= TIME_EPSILON_S:
			return


func _next_phase() -> void:
	match phase:
		Phase.INTRO:
			phase = Phase.BUILD_UP
		Phase.BUILD_UP:
			phase = Phase.PRESSURE
		Phase.PRESSURE:
			phase = Phase.PEAK
		Phase.PEAK:
			phase = Phase.RECOVERY
		Phase.RECOVERY:
			phase = Phase.REWARD
		Phase.REWARD:
			phase = Phase.INTRO
	phase_time = 0.0


func _effective_duration() -> float:
	var duration := _phase_duration()
	if _is_combat_phase() and clear_strength > 0.0:
		var phase_scale := lerpf(1.0, clampf(definition.min_combat_phase_scale, 0.01, 1.0),
			clear_strength)
		duration *= phase_scale
	return maxf(0.0, duration)


func _phase_duration() -> float:
	match phase:
		Phase.INTRO:
			return maxf(0.0, definition.intro_duration_s)
		Phase.BUILD_UP:
			return maxf(0.0, definition.build_up_duration_s)
		Phase.PRESSURE:
			return maxf(0.0, definition.pressure_duration_s)
		Phase.PEAK:
			return maxf(0.0, definition.peak_duration_s)
		Phase.RECOVERY:
			return maxf(0.0, definition.recovery_duration_s)
		Phase.REWARD:
			return maxf(0.0, definition.reward_duration_s)
	return 0.0


func _intensity() -> float:
	var progress := clampf(phase_time / maxf(_effective_duration(), TIME_EPSILON_S), 0.0, 1.0)
	match phase:
		Phase.INTRO:
			return clampf(definition.intro_intensity, 0.0, 1.0)
		Phase.BUILD_UP:
			return clampf(lerpf(definition.intro_intensity, definition.build_up_intensity, progress),
				0.0, 1.0)
		Phase.PRESSURE:
			return clampf(lerpf(definition.build_up_intensity, definition.pressure_intensity, progress),
				0.0, 1.0)
		Phase.PEAK:
			return clampf(lerpf(definition.pressure_intensity, definition.peak_intensity, progress),
				0.0, 1.0)
		Phase.RECOVERY:
			return clampf(definition.recovery_intensity, 0.0, 1.0)
		Phase.REWARD:
			return clampf(definition.reward_intensity, 0.0, 1.0)
	return 0.0


func _clear_strength(metrics: EncounterMetrics) -> float:
	if fixed_lock or daily:
		return 0.0
	if metrics.time + TIME_EPSILON_S < definition.performance_warmup_s:
		return 0.0
	if metrics.seconds_since_player_damage < definition.recent_damage_grace_s:
		return 0.0
	var rate := metrics.kills_per_second(definition.performance_window_s)
	return clampf(rate / maxf(definition.fast_clear_kills_per_second, MIN_RATE), 0.0, 1.0)


func _update_dead_period(dt: float, metrics: EncounterMetrics) -> void:
	var empty := metrics.enemy_population == 0 and metrics.hostile_projectile_count == 0
	if not _is_combat_phase() or not empty or definition.dead_period_s <= 0.0:
		_empty_time = 0.0
		dead_period = false
		return
	_empty_time += dt
	dead_period = _empty_time + TIME_EPSILON_S >= definition.dead_period_s


func _is_combat_phase() -> bool:
	return phase == Phase.INTRO or phase == Phase.BUILD_UP \
		or phase == Phase.PRESSURE or phase == Phase.PEAK
