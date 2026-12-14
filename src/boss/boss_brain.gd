class_name BossBrain
extends Node
## Boss behaviour component. Watches Health and switches BossPhaseDefs at
## their thresholds: swaps emitter patterns and movement, clears bullets
## with a pause, and runs telegraphed beam sweeps (warning line first, then
## a damaging beam registered as a world hazard).

signal phase_changed(index: int)
## The player overlapped an active beam this tick.
signal beam_hit_player(at: Vector2)
## The retreat move carried the boss fully off-screen.
signal retreat_finished
## The staged death chain finished (emitted just before defeat).
signal death_finished

enum Mode { ENTRANCE, FIGHT, RETREAT, DYING, GONE }

const RETREAT_X_CAP := 1690.0

var def: BossDef
var phase_index := -1
var beams_fired := 0

## Choreography state. Entrance starts on the first tick; retreat and death
## are requested by the owner (GameWorld) so the boss never pops out of play.
var mode := Mode.ENTRANCE
var entrance_left := 0.0
var retreat_left := 0.0
var death_left := 0.0
var retreat_done := false
var death_done := false
var explosions_emitted := 0
## While a typing segment owns the phase, the hull stays put, its guns are
## silent and only typing damage may reach its health.
var typing_hold := false

var _typing_hold_position := Vector2.ZERO
var _manual_pattern: PatternDef
var _manual_bursts_left := 0
var _manual_burst_timer := 0.0

var _beam_timer := 0.0
var _beams: Array[Dictionary] = []
var _transition := 0.0
var _entrance_started := false
var _core: Hitbox
var _parts: Array[BossPart] = []
var _retreat_target_x := 0.0
var _retreat_velocity := Vector2.ZERO
var _death_total := 0.0
var _death_interval := 0.0
var _death_explosions := 0
var attack_clock: BossAttackClock
var pressure := BossPressure.new()
var _pressure_ready := false
var _guarded: Dictionary = {}

@onready var body: Entity = get_parent()
@onready var health: Health = body.health()
@onready var mover: Mover = body.get_component(Mover)


func _ready() -> void:
	_parts.clear()
	for child in body.get_children():
		var part := child as BossPart
		if part:
			_parts.append(part)
			if not part.destroyed.is_connected(_on_part_destroyed):
				part.destroyed.connect(_on_part_destroyed)


func emitters() -> Array[Emitter]:
	var out: Array[Emitter] = []
	for e in body.get_components(Emitter):
		out.append(e)
	return out


## Fires an arbitrary pattern through the first gun, reusing the emitter's
## normal volley path so aimed shots, spin, rank, burst spacing and muzzle
## events behave exactly as they do during a phase. The first volley is
## immediate; any remaining bursts are timed by the brain because the gun is
## otherwise disabled by the typing hold. The gun's scheduled state is
## restored around every manual volley; only its fired-shot counters remain.
func fire_pattern(pattern: PatternDef, world: WorldContext) -> bool:
	if pattern == null or world == null or world.bullets == null:
		return false
	if not _fire_manual_volley(pattern, world):
		return false
	_manual_pattern = pattern
	_manual_bursts_left = maxi(0, pattern.bursts - 1)
	_manual_burst_timer = pattern.burst_gap
	return true


func _fire_manual_volley(pattern: PatternDef, world: WorldContext) -> bool:
	var guns := emitters()
	if guns.is_empty():
		return false
	var gun := guns[0]
	if not is_instance_valid(gun):
		return false
	var old_patterns := gun.patterns
	var old_index := gun._pattern_index
	var old_bursts := gun._bursts_left
	var old_burst_timer := gun._burst_timer
	var old_spin := gun.spin
	gun.patterns = [pattern] as Array[PatternDef]
	gun._pattern_index = 0
	gun._bursts_left = 1
	gun._burst_timer = 0.0
	gun._fire_volley(world)
	gun.patterns = old_patterns
	gun._pattern_index = old_index
	gun._bursts_left = old_bursts
	gun._burst_timer = old_burst_timer
	gun.spin = old_spin
	return true


func _tick_manual_bursts(dt: float, world: WorldContext) -> void:
	if _manual_pattern == null or _manual_bursts_left <= 0:
		return
	_manual_burst_timer -= dt
	if _manual_burst_timer > 0.0:
		return
	if _fire_manual_volley(_manual_pattern, world):
		_manual_bursts_left -= 1
		_manual_burst_timer = _manual_pattern.burst_gap
	else:
		_manual_bursts_left = 0
	if _manual_bursts_left <= 0:
		_manual_pattern = null


## Holds or releases the boss for typing. Holding is position-based rather
## than a mover replacement so the phase's move definition resumes untouched.
func set_typing_hold(value: bool) -> void:
	if typing_hold == value:
		return
	typing_hold = value
	if typing_hold:
		_typing_hold_position = body.position
		for e in emitters():
			e.enabled = false
		for part in _parts:
			if is_instance_valid(part):
				part.guns_enabled(false)
	else:
		for e in emitters():
			e.enabled = mode == Mode.FIGHT and _transition <= 0.0
		for part in _parts:
			if is_instance_valid(part):
				part.guns_enabled(mode == Mode.FIGHT)


func tick(dt: float, world: WorldContext) -> void:
	if not _entrance_started:
		_begin_entrance()
	match mode:
		Mode.RETREAT:
			_tick_retreat(dt)
			return
		Mode.DYING:
			_tick_death(dt)
			return
		Mode.GONE:
			return
	if mode == Mode.ENTRANCE:
		_tick_entrance(dt)
	_ensure_pressure()
	if def.arena_front_x > 0.0 and mode == Mode.FIGHT and not typing_hold:
		body.position = BossArena.clamp_center(def, body.position, world.bounds)
	if mode == Mode.ENTRANCE or mode == Mode.FIGHT:
		var frac := health.fraction() if health != null else 1.0
		var want := pressure.advance(frac, dt, phase_index)
		if want >= 0 and want != phase_index and want < def.phases.size():
			_enter_phase(want, world)
		pressure.sync_parts(_parts)
		_play_warnings()
		if pressure.consume_enrage() and def != null and VFX.has_def(def.phase_vfx):
			VFX.play(def.phase_vfx, body.global_position)
	if _transition > 0.0:
		_transition -= dt
		for e in emitters():
			e.enabled = _transition <= 0.0 and not typing_hold
	_tick_manual_bursts(dt, world)
	if typing_hold:
		body.position = _typing_hold_position
		for e in emitters():
			e.enabled = false
		for part in _parts:
			if is_instance_valid(part):
				part.guns_enabled(false)
		if not _beams.is_empty():
			_clear_beams(world)
		return
	if world.drive_behaviors:
		_tick_attack_clock(dt, world)
	_tick_beams(dt, world)
	_tick_muzzle_guard(world)


## Once true the boss cannot be hurt; the weak-point hitbox is armored.
func is_invulnerable() -> bool:
	return mode == Mode.ENTRANCE or typing_hold


func is_entering() -> bool:
	return mode == Mode.ENTRANCE


func is_retreating() -> bool:
	return mode == Mode.RETREAT


func is_dying() -> bool:
	return mode == Mode.DYING


## Start the time-limit retreat. The boss glides off-screen, then frees.
func begin_retreat(world: WorldContext) -> void:
	if mode == Mode.RETREAT or mode == Mode.DYING or mode == Mode.GONE:
		return
	_entrance_started = true
	mode = Mode.RETREAT
	_set_core_protected(false)
	_stop_attacks(world)
	var ph := _choreo()
	retreat_left = maxf(ph.retreat_time if ph else 1.2, 0.001)
	retreat_done = false
	var margin := def.scaled_size().x * 0.5 + 60.0 if def else 200.0
	# GameWorld culls enemies past x=1700; finish the retreat before that.
	_retreat_target_x = minf(world.bounds.end.x + margin, RETREAT_X_CAP)
	var dx := maxf(_retreat_target_x - body.position.x, 1.0)
	_retreat_velocity = Vector2(dx / retreat_left, 0.0)
	if def and VFX.has_def(def.phase_vfx):
		VFX.play(def.phase_vfx, body.global_position, {"rotation": PI})


## Start the staged death chain. boss_defeated fires after the last burst.
func begin_death(world: WorldContext) -> void:
	if mode == Mode.DYING or mode == Mode.GONE:
		return
	_entrance_started = true
	mode = Mode.DYING
	_set_core_protected(false)
	_stop_attacks(world)
	var ph := _choreo()
	_death_total = maxf(ph.death_time if ph else 1.5, 0.0)
	death_left = _death_total
	_death_explosions = maxi(ph.death_explosions if ph else 1, 0)
	_death_interval = _death_total / float(maxi(_death_explosions, 1))
	explosions_emitted = 0
	death_done = false


func _begin_entrance() -> void:
	_entrance_started = true
	var ph := _choreo()
	entrance_left = maxf(ph.entrance_time if ph else 0.0, 0.0)
	if entrance_left <= 0.0:
		mode = Mode.FIGHT
		return
	mode = Mode.ENTRANCE
	_set_core_protected(true)


func _tick_entrance(dt: float) -> void:
	entrance_left = maxf(0.0, entrance_left - dt)
	if entrance_left <= 0.0:
		mode = Mode.FIGHT
		_refresh_core_armor()


func _tick_retreat(dt: float) -> void:
	retreat_left = maxf(0.0, retreat_left - dt)
	body.position += _retreat_velocity * dt
	if retreat_done:
		return
	if body.position.x >= _retreat_target_x - 0.5:
		_complete_retreat()
	elif retreat_left <= 0.0:
		body.position.x = maxf(body.position.x, _retreat_target_x)
		_complete_retreat()


func _complete_retreat() -> void:
	if retreat_done:
		return
	retreat_done = true
	mode = Mode.GONE
	retreat_finished.emit()


func _tick_death(dt: float) -> void:
	death_left = maxf(0.0, death_left - dt)
	if _death_total <= 0.0:
		_finish_death()
		return
	var elapsed := _death_total - death_left
	while (explosions_emitted < _death_explosions
			and elapsed >= float(explosions_emitted) * _death_interval):
		_play_death_explosion(explosions_emitted)
	if death_left <= 0.0:
		_finish_death()


func _play_death_explosion(index: int) -> void:
	var id: StringName = &"explode_medium"
	var ph := _choreo()
	if ph and not ph.death_vfx_ids.is_empty():
		id = ph.death_vfx_ids[index % ph.death_vfx_ids.size()]
	var spread := def.scaled_size().length() * 0.18 if def else 40.0
	var angle := float(index) * 2.399963
	var at := body.global_position + Vector2(cos(angle), sin(angle)) * spread
	if VFX.has_def(id):
		VFX.play(id, at)
	explosions_emitted += 1


func _finish_death() -> void:
	if death_done:
		return
	death_done = true
	mode = Mode.GONE
	var id: StringName = def.death_vfx if def else &"explode_boss"
	if VFX.has_def(id):
		VFX.play(id, body.global_position)
	explosions_emitted += 1
	death_finished.emit()
	EventBus.boss_defeated.emit(def.display_name if def else "", body.global_position)


func _choreo() -> BossPhaseDef:
	return def.phases[0] if def and not def.phases.is_empty() else null


func _set_core_protected(protected: bool) -> void:
	var core := _resolve_core()
	if core:
		core.armored = protected


## The core is the named CoreHitbox (armoured or not); fall back to the first
## non-part weak point for older shapes.
func _resolve_core() -> Hitbox:
	if _core != null and is_instance_valid(_core):
		return _core
	var named := body.get_node_or_null(^"CoreHitbox")
	if named is Hitbox:
		_core = named as Hitbox
		return _core
	for hb in body.get_components(Hitbox):
		var h := hb as Hitbox
		if not h.armored and not h is BossPart.PartHitbox:
			_core = h
			break
	return _core


## Armour follows the entrance and the exposing parts: the core only opens
## once every part flagged exposes_core is gone.
func _refresh_core_armor() -> void:
	if mode == Mode.RETREAT or mode == Mode.DYING or mode == Mode.GONE:
		_set_core_protected(false)
		return
	_set_core_protected(mode == Mode.ENTRANCE or _has_live_exposing_parts())


func _has_live_exposing_parts() -> bool:
	for part in _parts:
		if is_instance_valid(part) and not part.dead and part.part_def != null and part.part_def.exposes_core:
			return true
	return false


func _on_part_destroyed(part: BossPart) -> void:
	if part != null and part.part_def != null:
		pressure.note_part_destroyed(String(part.part_def.id), part.part_def.hp)
	_refresh_core_armor()


func _stop_attacks(world: WorldContext) -> void:
	for e in emitters():
		e.enabled = false
	for part in _parts:
		if is_instance_valid(part):
			part.guns_enabled(false)
	if world:
		_clear_beams(world)


func _ensure_pressure() -> void:
	if _pressure_ready:
		return
	_pressure_ready = true
	pressure.setup(def, _parts)


func _play_warnings() -> void:
	if typing_hold or body == null:
		return
	for row in pressure.due_warnings():
		var style := String(row.get("style", ""))
		var id := pressure.warning_vfx(style)
		if not VFX.has_def(id):
			continue
		var length := body.global_position.x + 40.0
		VFX.play(id, body.global_position, {"rotation": PI, "length": length})


func _enter_phase(i: int, world: WorldContext) -> void:
	var first := phase_index < 0
	phase_index = i
	var ph := def.phases[i]
	if ph.move:
		mover.set_move(ph.move)
	for e in emitters():
		e.configure(ph.patterns, _scaled_fire_interval(ph.fire_interval, world), 1.2 if first else 0.9)
		e.telegraph = ph.telegraph
		if world != null and world.telegraph_scale != 1.0:
			e.telegraph = ph.telegraph * world.telegraph_scale
		if world.drive_behaviors:
			e.scripted = true
	if attack_clock != null and not first:
		attack_clock.notify_phase(i)
	_beam_timer = _scaled_fire_interval(ph.beam_interval, world) * 0.6
	_clear_beams(world)
	if not first:
		_transition = 0.9
		var cancelled := world.bullets.cancel_all(BulletField.Team.ENEMY) if world.bullets else PackedVector2Array()
		EventBus.bullets_cancelled.emit(body.global_position, cancelled.size())
		EventBus.vfx_requested.emit(def.phase_vfx, body.global_position, 0.0)
	var telegraph_rank := 0.0 if world == null else world.rank
	var telegraph_id := DifficultyLevel.Id.NORMAL if world == null else world.difficulty_id
	pressure.plan_phase(ph, DifficultyLevel.telegraph_difficulty(telegraph_rank, telegraph_id))
	phase_changed.emit(i)
	EventBus.boss_phase_changed.emit(i)


func _tick_beams(dt: float, world: WorldContext) -> void:
	var ph := def.phases[phase_index]
	if ph.beam_interval > 0.0 and _transition <= 0.0:
		_beam_timer -= dt
		if _beam_timer <= 0.0:
			_beam_timer = _scaled_fire_interval(ph.beam_interval, world)
			_start_volley(ph, world)
	var i := 0
	world.hazards.clear()
	while i < _beams.size():
		var b: Dictionary = _beams[i]
		b.t += dt
		var origin: Vector2 = body.global_position + Vector2(-def.scaled_size().x * 0.4, 0)
		var y: float = b.y
		var rect := Rect2(0, y - ph.beam_width * 0.5, origin.x, ph.beam_width)
		var warn := ph.beam_warning
		if world.telegraph_scale != 1.0:
			warn *= world.telegraph_scale
		if b.t < warn:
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
	var origin := body.global_position + Vector2(-def.scaled_size().x * 0.4, 0)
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


## Fire-rate scale. 1 returns `base` unchanged so a NORMAL boss keeps the
## authored interval bit for bit.
func _scaled_fire_interval(base: float, world: WorldContext) -> float:
	if world != null and world.enemy_fire_scale > 0.0 and world.enemy_fire_scale != 1.0:
		return base / world.enemy_fire_scale
	return base


func _tick_attack_clock(dt: float, world: WorldContext) -> void:
	if def == null:
		return
	if attack_clock == null:
		attack_clock = BossAttackClock.new()
		var seed_value := 1
		if world.rng != null:
			seed_value = world.rng.child("boss-attack").seed_value
		attack_clock.setup(def, seed_value)
	if mode == Mode.RETREAT or mode == Mode.DYING or mode == Mode.GONE:
		return
	var frac := health.fraction() if health != null else 1.0
	var clock_dt := dt
	if world.enemy_fire_scale != 1.0:
		clock_dt = dt * world.enemy_fire_scale
	var step := attack_clock.tick(clock_dt, frac)
	if attack_clock.windup_edge:
		for e in emitters():
			e.telegraphed.emit()
	if String(step.get("state", "")) != AttackScheduler.STATE_FIRE:
		return
	var index := int(step.get("pattern_index", -1))
	if index < 0:
		return
	for e in emitters():
		e.select_pattern(index)
		e.trigger_volley(world)


func _exit_tree() -> void:
	for b in _beams:
		VFX.stop(b.handle)
	_beams.clear()


## Holds each gun's fire while the player is point-blank at its muzzle. Only
## acts in a plain fight: transitions, typing holds and death own `enabled`
## otherwise, and the guard restores exactly the guns it held.
func _tick_muzzle_guard(world: WorldContext) -> void:
	if def == null or def.muzzle_safe_radius <= 0.0:
		return
	var active := mode == Mode.FIGHT and _transition <= 0.0 and not typing_hold
	var r2 := def.muzzle_safe_radius * def.muzzle_safe_radius
	for e in emitters():
		var close := active and world.player_alive \
			and e.global_position.distance_squared_to(world.player_pos) < r2
		if close and e.enabled:
			e.enabled = false
			_guarded[e] = true
		elif _guarded.has(e) and (not close or not active):
			_guarded.erase(e)
			if active:
				e.enabled = true
	for part in _parts:
		if not is_instance_valid(part) or part.dead:
			continue
		var close := active and world.player_alive \
			and part.global_position.distance_squared_to(world.player_pos) < r2
		if close and not _guarded.has(part):
			part.guns_enabled(false)
			_guarded[part] = true
		elif _guarded.has(part) and not close:
			_guarded.erase(part)
			if active:
				part.guns_enabled(true)
