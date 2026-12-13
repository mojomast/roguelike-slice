class_name EndlessDirector
extends RefCounted
## ENDLESS-1: standalone state machine for the future endless mode. It never
## touches the scene tree or gameplay nodes; each tick returns a plain
## Dictionary describing the phase, wave and any one-shot request
## ("spawn_wave", "spawn_boss", "offer_shop"). A later wiring ticket feeds it
## enemies_alive and turns those requests into real spawns.
##
## A normal wave runs WAVE -> CLEARING -> INTERMISSION. Every BOSS_EVERY waves a
## BOSS wave replaces WAVE. A wave is cleared when its last enemy dies or
## WAVE_TIMEOUT_S elapses, so one stuck enemy can never stall the run.
##
## Escalation lives in static curves so callers and tests can ask about any wave
## without ticking the director.

enum Phase { WAVE, CLEARING, INTERMISSION, BOSS }

const PHASE_NAMES: Array[String] = ["WAVE", "CLEARING", "INTERMISSION", "BOSS"]

## Hard ceiling on one wave's fight, measured from the spawn request.
const WAVE_TIMEOUT_S := 45.0
## Short settle beat after the last kill before the intermission starts.
const CLEAR_HOLD_S := 0.5
## Pause between waves; the next wave spawns when this elapses.
const INTERMISSION_S := 2.5
## A boss wave lands on every BOSS_EVERY-th wave (1-based).
const BOSS_EVERY := 5
## A shop is offered on every SHOP_EVERY-th wave (1-based).
const SHOP_EVERY := 3

## Escalation curves. Each starts at a baseline, grows linearly with the wave,
## then bends towards a soft cap: strictly increasing and never above the cap.
const BASE_BUDGET := 8.0
const BUDGET_GROWTH := 1.1
const BUDGET_CAP := 120.0
const BASE_SPEED_MULT := 1.0
const SPEED_GROWTH := 0.045
const SPEED_CAP := 2.6
const BASE_BULLET_MULT := 1.0
const BULLET_GROWTH := 0.04
const BULLET_CAP := 2.4

var phase: int = Phase.WAVE
var wave_index := 0

var _phase_time := 0.0
var _wave_time := 0.0
var _saw_enemies := false
var _spawn_pending := true


## Advances one fixed step and reports the resulting phase plus at most one
## request. Requests are one-shot: emitting one clears it for the next tick.
func tick(dt: float, enemies_alive: int) -> Dictionary:
	var request := ""
	match phase:
		Phase.WAVE, Phase.BOSS:
			_advance_wave(dt, enemies_alive)
			if _spawn_pending:
				_spawn_pending = false
				_wave_time = 0.0
				request = "spawn_boss" if phase == Phase.BOSS else "spawn_wave"
			elif _is_cleared(enemies_alive):
				phase = Phase.CLEARING
				_phase_time = 0.0
		Phase.CLEARING:
			_phase_time += maxf(dt, 0.0)
			if _phase_time >= CLEAR_HOLD_S:
				_enter_intermission()
				if _is_shop_wave(wave_index):
					request = "offer_shop"
		Phase.INTERMISSION:
			_phase_time += maxf(dt, 0.0)
			if _phase_time >= INTERMISSION_S:
				_start_next_wave()
				request = "spawn_boss" if phase == Phase.BOSS else "spawn_wave"
	return _report(request)


func phase_name() -> String:
	return PHASE_NAMES[clampi(phase, 0, PHASE_NAMES.size() - 1)]


func to_dict() -> Dictionary:
	return {
		"phase": phase,
		"wave_index": wave_index,
		"phase_time": _phase_time,
		"wave_time": _wave_time,
		"saw_enemies": _saw_enemies,
		"spawn_pending": _spawn_pending,
	}


## Restores a snapshot produced by to_dict(). Values are clamped so a corrupt
## save can never wedge the state machine.
func from_dict(data: Dictionary) -> void:
	phase = clampi(int(data.get("phase", Phase.WAVE)), 0, PHASE_NAMES.size() - 1)
	wave_index = maxi(int(data.get("wave_index", 0)), 0)
	_phase_time = maxf(float(data.get("phase_time", 0.0)), 0.0)
	_wave_time = maxf(float(data.get("wave_time", 0.0)), 0.0)
	_saw_enemies = bool(data.get("saw_enemies", false))
	_spawn_pending = bool(data.get("spawn_pending", false))


## Spawn budget for a wave, in the same abstract units WaveComposer consumes.
static func budget_for_wave(index: int) -> float:
	return _soft_curve(BASE_BUDGET, BUDGET_GROWTH, BUDGET_CAP, index)


static func speed_mult_for_wave(index: int) -> float:
	return _soft_curve(BASE_SPEED_MULT, SPEED_GROWTH, SPEED_CAP, index)


static func bullet_mult_for_wave(index: int) -> float:
	return _soft_curve(BASE_BULLET_MULT, BULLET_GROWTH, BULLET_CAP, index)


static func is_boss_wave(index: int) -> bool:
	return (maxi(index, 0) + 1) % BOSS_EVERY == 0


static func _is_shop_wave(index: int) -> bool:
	return (maxi(index, 0) + 1) % SHOP_EVERY == 0


func _advance_wave(dt: float, enemies_alive: int) -> void:
	_wave_time += maxf(dt, 0.0)
	if enemies_alive > 0:
		_saw_enemies = true


func _is_cleared(enemies_alive: int) -> bool:
	return (_saw_enemies and enemies_alive <= 0) or _wave_time >= WAVE_TIMEOUT_S


func _enter_intermission() -> void:
	phase = Phase.INTERMISSION
	_phase_time = 0.0


func _start_next_wave() -> void:
	wave_index += 1
	_saw_enemies = false
	_wave_time = 0.0
	_phase_time = 0.0
	_spawn_pending = false
	phase = Phase.BOSS if is_boss_wave(wave_index) else Phase.WAVE


func _report(request: String) -> Dictionary:
	return {
		"phase": phase_name(),
		"wave_index": wave_index,
		"request": request,
		"budget": budget_for_wave(wave_index),
		"speed_mult": speed_mult_for_wave(wave_index),
		"bullet_mult": bullet_mult_for_wave(wave_index),
	}


static func _soft_curve(start: float, growth: float, cap: float, index: int) -> float:
	var span := maxf(cap - start, 0.0)
	if span <= 0.0:
		return cap
	var raw := growth * float(maxi(index, 0))
	return start + span * raw / (span + raw)
