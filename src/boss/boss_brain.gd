class_name BossBrain
extends Node
## Boss behaviour component. Watches Health and switches BossPhaseDefs at
## their thresholds: swaps emitter patterns and movement, clears bullets
## with a pause, and runs telegraphed beam sweeps (warning line first, then
## a damaging beam registered as a world hazard).

signal phase_changed(index: int)
## The player overlapped an active beam this tick.
signal beam_hit_player(at: Vector2)

var def: BossDef
var phase_index := -1
var beams_fired := 0

var _beam_timer := 0.0
var _beams: Array[Dictionary] = []
var _transition := 0.0

@onready var body: Entity = get_parent()
@onready var health: Health = body.health()
@onready var mover: Mover = body.get_component(Mover)


func emitters() -> Array[Emitter]:
	var out: Array[Emitter] = []
	for e in body.get_components(Emitter):
		out.append(e)
	return out


func tick(dt: float, world: WorldContext) -> void:
	var want := _phase_for(health.fraction())
	if want != phase_index:
		_enter_phase(want, world)
	if _transition > 0.0:
		_transition -= dt
		for e in emitters():
			e.enabled = _transition <= 0.0
	_tick_beams(dt, world)


func _phase_for(frac: float) -> int:
	var idx := 0
	for i in def.phases.size():
		if frac <= def.phases[i].starts_below:
			idx = i
	return idx


func _enter_phase(i: int, world: WorldContext) -> void:
	var first := phase_index < 0
	phase_index = i
	var ph := def.phases[i]
	if ph.move:
		mover.set_move(ph.move)
	for e in emitters():
		e.configure(ph.patterns, ph.fire_interval, 1.2 if first else 0.9)
		e.telegraph = ph.telegraph
	_beam_timer = ph.beam_interval * 0.6
	_clear_beams(world)
	if not first:
		_transition = 0.9
		var cancelled := world.bullets.cancel_all(BulletField.Team.ENEMY) if world.bullets else PackedVector2Array()
		EventBus.bullets_cancelled.emit(body.global_position, cancelled.size())
		EventBus.vfx_requested.emit(def.phase_vfx, body.global_position, 0.0)
	phase_changed.emit(i)
	EventBus.boss_phase_changed.emit(i)


func _tick_beams(dt: float, world: WorldContext) -> void:
	var ph := def.phases[phase_index]
	if ph.beam_interval > 0.0 and _transition <= 0.0:
		_beam_timer -= dt
		if _beam_timer <= 0.0:
			_beam_timer = ph.beam_interval
			_start_volley(ph, world)
	var i := 0
	world.hazards.clear()
	while i < _beams.size():
		var b: Dictionary = _beams[i]
		b.t += dt
		var origin: Vector2 = body.global_position + Vector2(-def.size.x * 0.4, 0)
		var y: float = b.y
		var rect := Rect2(0, y - ph.beam_width * 0.5, origin.x, ph.beam_width)
		if b.t < ph.beam_warning:
			VFX.set_param(b.handle, &"position", Vector2(origin.x, y))
			world.hazards.append(rect)
		elif not b.firing:
			b.firing = true
			VFX.stop(b.handle)
			b.handle = VFX.play(&"boss_beam", Vector2(origin.x, y), {"rotation": PI, "length": origin.x + 40.0})
			beams_fired += 1
			world.hazards.append(rect)
		elif b.t < ph.beam_warning + ph.beam_duration:
			VFX.set_param(b.handle, &"position", Vector2(origin.x, y))
			world.hazards.append(rect)
			if world.player_alive and rect.grow(-ph.beam_width * 0.2).has_point(world.player_pos):
				beam_hit_player.emit(world.player_pos)
		else:
			VFX.stop(b.handle)
			_beams.remove_at(i)
			continue
		i += 1


func _start_volley(ph: BossPhaseDef, world: WorldContext) -> void:
	var origin := body.global_position + Vector2(-def.size.x * 0.4, 0)
	for k in ph.beam_count:
		var offset := (k - (ph.beam_count - 1) * 0.5) * ph.beam_spacing
		var y := clampf(world.player_pos.y + offset, 40.0, world.bounds.end.y - 40.0)
		var h := VFX.play(&"boss_beam_warning", Vector2(origin.x, y), {"rotation": PI, "length": origin.x + 40.0})
		_beams.append({"y": y, "t": 0.0, "firing": false, "handle": h})


func _clear_beams(world: WorldContext) -> void:
	for b in _beams:
		VFX.stop(b.handle)
	_beams.clear()
	world.hazards.clear()


func _exit_tree() -> void:
	for b in _beams:
		VFX.stop(b.handle)
	_beams.clear()
