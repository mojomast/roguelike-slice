class_name BossAttackClock
extends RefCounted
## Turns a BossDef's phases into AttackScheduler phases and keeps the
## authored fire interval. Each pattern is one weighted attack. `gap_s` is
## the interval minus any telegraph windup, so the volley rate matches the
## emitter the clock replaces. Enrage still runs inside the scheduler; the
## gap itself stays on the authored interval so a low-HP phase does not
## silently double its bullet count.

var scheduler := AttackScheduler.new()
var shots_fired := 0
var last_attack_id := ""
var last_state := ""
var windup_edge := false

var _index_of: Dictionary = {}
var _arm_s: Array[float] = []
var _windup_s: Array[float] = []
var _arm_left := 0.0
var _in_windup := false


func setup(def: BossDef, seed_value: int) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value
	scheduler.setup(_phases(def), rng)
	_arm_into(0)


func notify_phase(index: int) -> void:
	scheduler.set_phase("phase_%d" % index)
	_in_windup = false
	_arm_into(index)


func tick(dt: float, hp_ratio: float) -> Dictionary:
	windup_edge = false
	if _arm_left > 0.0:
		_arm_left = maxf(0.0, _arm_left - dt)
		if _arm_left > 0.0:
			last_state = "arm"
			return {"state": "arm", "attack_id": "", "pattern_index": -1}
	var result := scheduler.tick(dt, hp_ratio)
	var state := String(result.get("state", ""))
	var attack_id := String(result.get("attack_id", ""))
	if state == AttackScheduler.STATE_WINDUP and not _in_windup:
		windup_edge = true
	_in_windup = state == AttackScheduler.STATE_WINDUP
	var pattern_index := -1
	if _index_of.has(attack_id):
		pattern_index = int(_index_of[attack_id])
	if state == AttackScheduler.STATE_FIRE:
		shots_fired += 1
		last_attack_id = attack_id
	last_state = state
	return {"state": state, "attack_id": attack_id, "pattern_index": pattern_index}


func _arm_into(index: int) -> void:
	var arm := 0.9
	var windup := 0.0
	if index >= 0 and index < _arm_s.size():
		arm = _arm_s[index]
		windup = _windup_s[index]
	_arm_left = maxf(0.0, arm - windup)


func _phases(def: BossDef) -> Array:
	var phases: Array = []
	_index_of.clear()
	_arm_s.clear()
	_windup_s.clear()
	if def == null:
		return phases
	for i in def.phases.size():
		var ph := def.phases[i]
		var windup := 0.0
		if ph.telegraph > 0.0 and ph.telegraph < ph.fire_interval * 0.85:
			windup = ph.telegraph
		var gap := maxf(ph.fire_interval - windup, 0.0)
		var arm := 1.2 if i == 0 else 0.9
		_arm_s.append(arm)
		_windup_s.append(windup)
		var attacks: Array = []
		for p in ph.patterns.size():
			var pat := ph.patterns[p]
			var pid := "p%d_%d" % [i, p]
			if pat != null and pat.id != &"":
				pid = "p%d_%s" % [i, String(pat.id)]
			attacks.append({
				"id": pid,
				"weight": 1.0,
				"cooldown_s": 0.0,
				"windup_s": windup,
				"min_hp_ratio": 0.0,
				"max_hp_ratio": 1.0,
			})
			_index_of[pid] = p
		if attacks.is_empty():
			var hold_id := "p%d_hold" % i
			attacks.append({
				"id": hold_id,
				"weight": 1.0,
				"cooldown_s": 100000.0,
				"windup_s": 0.0,
			})
			_index_of[hold_id] = -1
		phases.append({"id": "phase_%d" % i, "gap_s": gap, "attacks": attacks})
	return phases
