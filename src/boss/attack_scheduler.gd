class_name AttackScheduler
extends RefCounted

const MAX_REPEATS: int = 2
const ENRAGE_HP_RATIO: float = 0.3
const ENRAGE_COOLDOWN_MULT: float = 0.5
const STATE_IDLE: String = "idle"
const STATE_WINDUP: String = "windup"
const STATE_FIRE: String = "fire"

var _phases: Array = []
var _rng: RandomNumberGenerator
var _active_phase: Dictionary = {}
var _cooldowns: Dictionary = {}
var _pending: Dictionary = {}
var _windup_left: float = 0.0
var _last_attack_id: String = ""
var _repeat_count: int = 0
## Optional phase key `gap_s`: after a shot, selection waits this long.
## 0 keeps the original "fire again as soon as an attack is eligible" rule.
var _gap_left: float = 0.0


func setup(phases: Array, rng: RandomNumberGenerator) -> void:
	_phases = phases.duplicate(true)
	_rng = rng
	if _phases.is_empty():
		set_phase("")
		return
	var first: Dictionary = _phases[0]
	set_phase(String(first.get("id", "")))


func set_phase(id: String) -> void:
	_active_phase = {}
	_cooldowns.clear()
	_pending = {}
	_windup_left = 0.0
	_last_attack_id = ""
	_repeat_count = 0
	_gap_left = 0.0
	for phase: Dictionary in _phases:
		if String(phase.get("id", "")) == id:
			_active_phase = phase
			return


func tick(dt: float, hp_ratio: float) -> Dictionary:
	var step: float = maxf(dt, 0.0)
	_tick_cooldowns(step, hp_ratio)
	if _pending.is_empty() and _gap_left > 0.0:
		_gap_left = maxf(0.0, _gap_left - step)
		if _gap_left > 0.0:
			return _result("", STATE_IDLE)
	if not _pending.is_empty():
		_windup_left = maxf(0.0, _windup_left - step)
		if _windup_left > 0.0:
			return _result(String(_pending.get("id", "")), STATE_WINDUP)
		return _fire_pending()
	var selected: Dictionary = _select_attack(hp_ratio)
	if selected.is_empty():
		return _result("", STATE_IDLE)
	_pending = selected.duplicate()
	_windup_left = maxf(0.0, float(selected.get("windup_s", 0.0)))
	if _windup_left > 0.0:
		return _result(String(selected.get("id", "")), STATE_WINDUP)
	return _fire_pending()


func _tick_cooldowns(dt: float, hp_ratio: float) -> void:
	var rate: float = 1.0
	if hp_ratio < ENRAGE_HP_RATIO:
		rate /= ENRAGE_COOLDOWN_MULT
	for id: String in _cooldowns:
		_cooldowns[id] = maxf(0.0, float(_cooldowns[id]) - dt * rate)


func _select_attack(hp_ratio: float) -> Dictionary:
	if _rng == null or _active_phase.is_empty():
		return {}
	var candidates: Array[Dictionary] = []
	var attacks: Array = _active_phase.get("attacks", [])
	for attack: Dictionary in attacks:
		if _eligible(attack, hp_ratio) and float(attack.get("weight", 1.0)) > 0.0:
			candidates.append(attack)
	if _repeat_count >= MAX_REPEATS and candidates.size() > 1:
		var alternatives: Array[Dictionary] = []
		for attack: Dictionary in candidates:
			if String(attack.get("id", "")) != _last_attack_id:
				alternatives.append(attack)
		if not alternatives.is_empty():
			candidates = alternatives
	var total: float = 0.0
	for attack: Dictionary in candidates:
		total += float(attack.get("weight", 1.0))
	if total <= 0.0:
		return {}
	var roll: float = _rng.randf() * total
	for attack: Dictionary in candidates:
		roll -= float(attack.get("weight", 1.0))
		if roll < 0.0:
			return attack
	return candidates[candidates.size() - 1]


func _eligible(attack: Dictionary, hp_ratio: float) -> bool:
	var id: String = String(attack.get("id", ""))
	if id.is_empty() or float(_cooldowns.get(id, 0.0)) > 0.0:
		return false
	return (hp_ratio >= float(attack.get("min_hp_ratio", 0.0))
			and hp_ratio <= float(attack.get("max_hp_ratio", 1.0)))


func _fire_pending() -> Dictionary:
	var id: String = String(_pending.get("id", ""))
	_cooldowns[id] = maxf(0.0, float(_pending.get("cooldown_s", 0.0)))
	if id == _last_attack_id:
		_repeat_count += 1
	else:
		_last_attack_id = id
		_repeat_count = 1
	_pending = {}
	_windup_left = 0.0
	_gap_left = maxf(0.0, float(_active_phase.get("gap_s", 0.0)))
	return _result(id, STATE_FIRE)


func _result(attack_id: String, state: String) -> Dictionary:
	return {"attack_id": attack_id, "state": state}
