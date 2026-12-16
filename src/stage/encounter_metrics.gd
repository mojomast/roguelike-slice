class_name EncounterMetrics
extends RefCounted

const DEFAULT_WINDOW_S := 6.0
const MAX_SAMPLES := 1024
const MIN_WINDOW_S := 0.000001

var window_s: float
var time := 0.0
var hostile_projectile_count := 0
var threatening_projectile_count := 0
var seconds_since_player_damage := 0.0
var enemy_population := 0
var free_movement_area_fraction := 1.0
var kills_this_tick := 0
var active_hazards := 0

var _times := PackedFloat32Array()
var _durations := PackedFloat32Array()
var _hostile := PackedFloat32Array()
var _threatening := PackedFloat32Array()
var _since_damage := PackedFloat32Array()
var _enemies := PackedFloat32Array()
var _free_area := PackedFloat32Array()
var _kills := PackedFloat32Array()
var _hazards := PackedFloat32Array()
var _immediate := PackedFloat32Array()
var _cursor := 0
var _count := 0


func _init(p_window_s: float = DEFAULT_WINDOW_S) -> void:
	window_s = maxf(p_window_s, MIN_WINDOW_S)
	_times.resize(MAX_SAMPLES)
	_durations.resize(MAX_SAMPLES)
	_hostile.resize(MAX_SAMPLES)
	_threatening.resize(MAX_SAMPLES)
	_since_damage.resize(MAX_SAMPLES)
	_enemies.resize(MAX_SAMPLES)
	_free_area.resize(MAX_SAMPLES)
	_kills.resize(MAX_SAMPLES)
	_hazards.resize(MAX_SAMPLES)
	_immediate.resize(MAX_SAMPLES)


func reset() -> void:
	time = 0.0
	hostile_projectile_count = 0
	threatening_projectile_count = 0
	seconds_since_player_damage = 0.0
	enemy_population = 0
	free_movement_area_fraction = 1.0
	kills_this_tick = 0
	active_hazards = 0
	_cursor = 0
	_count = 0


func tick(dt: float, p_hostile_projectile_count: int, p_threatening_projectile_count: int,
		p_seconds_since_player_damage: float, p_enemy_population: int,
		p_free_movement_area_fraction: float, p_kills_this_tick: int,
		p_active_hazards: int) -> void:
	if dt <= 0.0:
		return
	time += dt
	hostile_projectile_count = maxi(0, p_hostile_projectile_count)
	threatening_projectile_count = maxi(0, p_threatening_projectile_count)
	seconds_since_player_damage = maxf(0.0, p_seconds_since_player_damage)
	enemy_population = maxi(0, p_enemy_population)
	free_movement_area_fraction = clampf(p_free_movement_area_fraction, 0.0, 1.0)
	kills_this_tick = maxi(0, p_kills_this_tick)
	active_hazards = maxi(0, p_active_hazards)
	_times[_cursor] = time
	_durations[_cursor] = dt
	_hostile[_cursor] = float(hostile_projectile_count)
	_threatening[_cursor] = float(threatening_projectile_count)
	_since_damage[_cursor] = seconds_since_player_damage
	_enemies[_cursor] = float(enemy_population)
	_free_area[_cursor] = free_movement_area_fraction
	_kills[_cursor] = float(kills_this_tick)
	_hazards[_cursor] = float(active_hazards)
	_immediate[_cursor] = float(immediate_threat_count())
	_cursor = (_cursor + 1) % MAX_SAMPLES
	_count = mini(_count + 1, MAX_SAMPLES)


func immediate_threat_count() -> int:
	return threatening_projectile_count + active_hazards


func sample_count() -> int:
	return _count


func average_hostile_projectiles(requested_window_s: float = -1.0) -> float:
	return _weighted_average(_hostile, requested_window_s)


func average_threatening_projectiles(requested_window_s: float = -1.0) -> float:
	return _weighted_average(_threatening, requested_window_s)


func average_seconds_since_player_damage(requested_window_s: float = -1.0) -> float:
	return _weighted_average(_since_damage, requested_window_s)


func average_enemy_population(requested_window_s: float = -1.0) -> float:
	return _weighted_average(_enemies, requested_window_s)


func average_free_movement_area(requested_window_s: float = -1.0) -> float:
	return _weighted_average(_free_area, requested_window_s)


func average_active_hazards(requested_window_s: float = -1.0) -> float:
	return _weighted_average(_hazards, requested_window_s)


func peak_immediate_threats(requested_window_s: float = -1.0) -> float:
	var cutoff := time - _effective_window(requested_window_s)
	var peak := 0.0
	for i in _count:
		if _included_duration(i, cutoff) > 0.0:
			peak = maxf(peak, _immediate[i])
	return peak


func minimum_free_movement_area(requested_window_s: float = -1.0) -> float:
	var cutoff := time - _effective_window(requested_window_s)
	var minimum := 1.0
	var found := false
	for i in _count:
		if _included_duration(i, cutoff) > 0.0:
			minimum = minf(minimum, _free_area[i])
			found = true
	return minimum if found else free_movement_area_fraction


func rolling_kills(requested_window_s: float = -1.0) -> float:
	var cutoff := time - _effective_window(requested_window_s)
	var total := 0.0
	for i in _count:
		var included := _included_duration(i, cutoff)
		if included > 0.0:
			total += _kills[i] * included / maxf(_durations[i], MIN_WINDOW_S)
	return total


func kills_per_second(requested_window_s: float = -1.0) -> float:
	var coverage := window_coverage(requested_window_s)
	return rolling_kills(requested_window_s) / coverage if coverage > 0.0 else 0.0


func window_coverage(requested_window_s: float = -1.0) -> float:
	var cutoff := time - _effective_window(requested_window_s)
	var coverage := 0.0
	for i in _count:
		coverage += _included_duration(i, cutoff)
	return coverage


func has_full_window(requested_window_s: float = -1.0) -> bool:
	var effective := _effective_window(requested_window_s)
	return window_coverage(effective) + MIN_WINDOW_S >= effective


func _weighted_average(values: PackedFloat32Array, requested_window_s: float) -> float:
	var cutoff := time - _effective_window(requested_window_s)
	var total := 0.0
	var coverage := 0.0
	for i in _count:
		var included := _included_duration(i, cutoff)
		total += values[i] * included
		coverage += included
	return total / coverage if coverage > 0.0 else 0.0


func _included_duration(index: int, cutoff: float) -> float:
	return clampf(_times[index] - cutoff, 0.0, _durations[index])


func _effective_window(requested_window_s: float) -> float:
	return window_s if requested_window_s < 0.0 else maxf(requested_window_s, MIN_WINDOW_S)
