class_name BossPressure
extends RefCounted
## Phase clock, attack warnings and weak-point seals for one boss.
##
## PhaseTracker steps a single HP threshold per call, so a hit that skips
## several bands still plays the phases in order. TelegraphPlanner builds
## the warning lead for the phase's volleys. WeakPointModel opens and seals
## exposing parts; the core stays armoured until those parts are destroyed.

const ENRAGE_S := 75.0
const WEAK_OPEN_S := 6.0
const WEAK_CLOSED_S := 0.28
const TELEGRAPH_VFX := &"telegraph"
const BEAM_VFX := &"boss_beam_warning"

var tracker := PhaseTracker.new()
var weak_points := WeakPointModel.new()
var fight_time := 0.0

var _telegraphs: Array = []
var _phase_started := 0.0
var _enrage_sent := false


func setup(def: BossDef, parts: Array[BossPart]) -> void:
	var thresholds: Array[float] = []
	if def != null:
		for i in range(1, def.phases.size()):
			thresholds.append(def.phases[i].starts_below)
	tracker.configure(thresholds)
	tracker.enrage_at(ENRAGE_S)
	weak_points = WeakPointModel.new()
	var index := 0
	for part in parts:
		if part == null or part.part_def == null or not part.part_def.exposes_core:
			continue
		var id := String(part.part_def.id)
		if id.is_empty():
			continue
		# Stagger the seals so two gates are never shut on the same frame.
		weak_points.add_point(id, part.part_def.hp, WEAK_OPEN_S, WEAK_CLOSED_S, float(index) * 1.7)
		index += 1
	fight_time = 0.0
	_phase_started = 0.0
	_enrage_sent = false
	_telegraphs.clear()


## Phase index to enter, or -1 when the current phase holds.
## The first call returns 0 so the opening phase still starts on tick one.
func advance(hp_fraction: float, dt: float, current_phase: int) -> int:
	fight_time += maxf(dt, 0.0)
	if current_phase < 0:
		return 0
	var stepped := tracker.update(hp_fraction, fight_time)
	if stepped > current_phase:
		return stepped
	return -1


func consume_enrage() -> bool:
	if _enrage_sent or not tracker.is_enraged(fight_time):
		return false
	_enrage_sent = true
	return true


func plan_phase(ph: BossPhaseDef, difficulty: float) -> void:
	_telegraphs.clear()
	_phase_started = fight_time
	if ph == null:
		return
	var attacks: Array = []
	if ph.fire_interval > 0.0 and not ph.patterns.is_empty():
		for i in 3:
			attacks.append({
				"id": "burst_%d" % i,
				"t": ph.fire_interval * float(i + 1),
				"kind": "burst",
			})
	if ph.beam_interval > 0.0:
		attacks.append({
			"id": "beam",
			"t": ph.beam_interval * 0.6,
			"kind": "beam",
		})
	_telegraphs = TelegraphPlanner.plan(attacks, difficulty)


## Warnings whose lead has elapsed since the phase started. Each fires once.
func due_warnings() -> Array:
	var local := fight_time - _phase_started
	var out: Array = []
	for i in _telegraphs.size():
		var row: Dictionary = _telegraphs[i]
		if bool(row.get("shown", false)):
			continue
		if local + 0.0001 < float(row["warn_at"]):
			continue
		row["shown"] = true
		_telegraphs[i] = row
		out.append(row)
	return out


func warning_vfx(style: String) -> StringName:
	if style == "beam":
		return BEAM_VFX
	return TELEGRAPH_VFX


## Seals exposing parts while their cycle is closed. Authored armour stays on.
func sync_parts(parts: Array[BossPart]) -> void:
	weak_points.tick(fight_time)
	for part in parts:
		if part == null or not is_instance_valid(part) or part.dead:
			continue
		if part.part_def == null or not part.part_def.exposes_core or part.hitbox == null:
			continue
		var open := weak_points.is_exposed(String(part.part_def.id), fight_time)
		part.hitbox.armored = part.part_def.armored or not open


## Destroying a part spends its weak-point pool even if the seal was shut.
## t=0 sits in every staggered open window, so the hit is accepted.
func note_part_destroyed(id: String, hp: float) -> void:
	if id.is_empty():
		return
	weak_points.hit(id, maxf(hp, 1.0), 0.0)


func core_damage_scale() -> float:
	return weak_points.damage_multiplier()
