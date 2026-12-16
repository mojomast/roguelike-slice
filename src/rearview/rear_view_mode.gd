class_name RearViewMode
extends Node

const SNAPSHOT_SCRIPT = preload("res://src/rearview/run_snapshot.gd")

signal section_finished
signal rear_view_returned(result: Dictionary)

const FIXED_DT: float = RailSpace.FIXED_DT
const DT_EPSILON: float = RailSpace.FIXED_DT_EPSILON
const MIN_DURATION_S: float = 30.0
const MAX_DURATION_S: float = 60.0
const DEFAULT_DURATION_S: float = 40.0
const VIEWPORT_SIZE := Vector2(1280.0, 720.0)
const FOV_DEGREES: float = 60.0
const HORIZON: float = 0.5
const NEAR_PLANE: float = 0.1
const ENTITY_CAPACITY: int = 48
const INITIAL_ENTITY_COUNT: int = 6
const INITIAL_DEPTH_STEP: float = 5.0
const SPAWN_INTERVAL_S: float = 2.5
const SPAWN_DEPTH := Vector2(32.0, 44.0)
const SPAWN_X_RANGE := Vector2(-2.1, 2.1)
const SPAWN_Y_RANGE := Vector2(-1.3, 1.3)
const SPAWN_DRIFT_RANGE := Vector2(-0.15, 0.15)
const PLAYER_DEPTH: float = 4.0
const RETICLE_DEPTH: float = 18.0
const PLAYER_SPEED: float = 4.2
const PLAYER_RADIUS: float = 0.32
const PLAYER_LIMITS := Vector2(2.0, 1.15)
const FORWARD_SPEED: float = 8.0
const RAIL_DEPTH_BOUNDS := Vector2(-8.0, 160.0)
const RAIL_LATERAL_LIMIT: float = 16.0
const RAIL_VERTICAL_LIMIT: float = 16.0
const RAIL_MAX_AGE_S: float = 60.0
const HIT_COOLDOWN_S: float = 0.8
const DAMAGE_PER_HIT: float = 1.0
const SURVIVAL_SCORE: int = 10
const SURVIVAL_SCORE_TICKS: int = 60
const PASS_DEPTH_MARGIN: float = 0.5
const ENTITY_DEFS: Dictionary = {
	&"drone": {"radius": 0.42, "speed": 7.0, "wander": 1.5, "score": 100, "weight": 50},
	&"obstacle": {"radius": 0.58, "speed": 8.0, "wander": 0.0, "score": 50, "weight": 30},
	&"pickup": {"radius": 0.36, "speed": 8.0, "wander": 0.0, "score": 250, "weight": 20},
}

var projector: DepthProjector = DepthProjector.new(VIEWPORT_SIZE, FOV_DEGREES, 0.0, HORIZON, NEAR_PLANE)
var rail_space: RailSpace = RailSpace.new(ENTITY_CAPACITY)
var transition: RearTransition = RearTransition.new()
var presenter: RearViewPresenter = null
var flight: CampaignFlight
var weapons: RailWeapons
var grazes := RailGrazeModel.new()
var _dash_tick := -1000
var _dash_down := false
var entity_kinds: Dictionary = {}
var player_position := Vector3(0.0, 0.0, PLAYER_DEPTH)
var aim := Vector2.ZERO
var reduced_motion: bool = false
var elapsed: float = 0.0
var duration: float = DEFAULT_DURATION_S
var distance: float = 0.0

var _snapshot: SNAPSHOT_SCRIPT = null
var _rng := RandomNumberGenerator.new()
var _intent: Vector2 = Vector2.ZERO
var _score_state: Variant = 0
var _score_total: int = 0
var _health_state: Dictionary = {}
var _health_current: float = 0.0
var _hit_cooldown: float = 0.0
var _active_ticks: int = 0
var _next_spawn_time: float = SPAWN_INTERVAL_S
var _next_entity_id: int = 1
var _running: bool = false
var _finished: bool = false
var _finish_called: bool = false


func _ready() -> void:
	EventBus.pause_toggled.connect(_pause_weapons)
	presenter = get_node_or_null("Presenter") as RearViewPresenter
	if presenter != null:
		presenter.flight = flight
		if flight != null:
			return # begin() binds once the projection is initialized.
		presenter.bind(projector)
		_sync_presenter()


func _pause_weapons(paused: bool) -> void:
	if paused and weapons != null:
		weapons.cancel_charge(&"pause")
		weapons._clear_beams()
		weapons._publish()


func _exit_tree() -> void:
	if weapons != null:
		weapons.close()


func begin(snapshot: SNAPSHOT_SCRIPT, seed: int, duration_s: float = DEFAULT_DURATION_S) -> bool:
	if snapshot == null or not snapshot.is_valid() or _running:
		return false
	_snapshot = snapshot
	duration = clampf(duration_s, MIN_DURATION_S, MAX_DURATION_S)
	_rng = RandomNumberGenerator.new()
	_rng.seed = seed
	projector = DepthProjector.new(VIEWPORT_SIZE, FOV_DEGREES, 0.0, HORIZON, NEAR_PLANE)
	if flight != null:
		# An elevated chase camera separates the hull from the distant sight
		# without shifting only its artwork away from collision geometry.
		projector.fov_degrees = 70.0
		projector.horizon = 0.41
		projector.camera_offset = Vector2(0, 0.45)
	rail_space = RailSpace.new(ENTITY_CAPACITY)
	rail_space.max_age = RAIL_MAX_AGE_S
	rail_space.depth_bounds = RAIL_DEPTH_BOUNDS
	rail_space.lateral_limit = RAIL_LATERAL_LIMIT
	rail_space.vertical_limit = RAIL_VERTICAL_LIMIT
	transition = RearTransition.new()
	entity_kinds.clear()
	player_position = Vector3(0.0, 0.0, PLAYER_DEPTH)
	aim = Vector2.ZERO
	_intent = Vector2.ZERO
	_score_state = snapshot.get_score()
	_score_total = _read_score_total(_score_state)
	_health_state = snapshot.get_health()
	_health_current = float(_health_state.get("current", _health_state.get("hits", 0.0)))
	_hit_cooldown = 0.0
	elapsed = 0.0
	distance = 0.0
	_active_ticks = 0
	_dash_tick = -1000
	_dash_down = false
	grazes.clear()
	_next_spawn_time = SPAWN_INTERVAL_S
	_next_entity_id = 1
	_finish_called = false
	_finished = false
	_running = true
	if flight == null:
		for index in INITIAL_ENTITY_COUNT:
			_spawn_entity(float(index) * INITIAL_DEPTH_STEP)
	transition.start(reduced_motion)
	if presenter != null:
		presenter.bind(projector)
		_sync_presenter()
	return true


func set_intent(move: Vector2) -> void:
	_intent = move.limit_length(1.0)


func step(dt: float) -> bool:
	if not _running or absf(dt - FIXED_DT) > DT_EPSILON:
		return false
	transition.set_ship_input(_intent)
	transition.tick(dt)
	if transition.phase == RearTransition.Phase.ACTIVE:
		if transition.is_invulnerable():
			_hit_cooldown = maxf(_hit_cooldown, transition.grace_remaining)
		_tick_session(dt)
		if elapsed + DT_EPSILON >= duration or (flight != null and _health_current <= 0.0):
			transition.request_exit()
	if weapons != null and transition.phase != RearTransition.Phase.ACTIVE:
		weapons.step(flight._intent, dt)
	if transition.phase == RearTransition.Phase.DONE:
		_running = false
		_finished = true
		section_finished.emit()
	_sync_presenter()
	return true


func finish() -> Variant:
	if _snapshot == null or _finish_called:
		return null
	_finish_called = true
	if weapons != null:
		weapons.close()
	_running = false
	_finished = true
	_snapshot.apply_section_result(_score_state, _health_state)
	var result: Variant = _snapshot.take_result()
	if result is Dictionary:
		rear_view_returned.emit(result as Dictionary)
	return result


func is_running() -> bool:
	return _running


func is_finished() -> bool:
	return _finished


func current_score() -> int:
	return _score_total


func current_health() -> float:
	return _health_current


func heal(amount: float, cap: float) -> float:
	if _health_current <= 0.0 or _finished or not is_finite(amount) or amount <= 0.0:
		return 0.0
	var restored := clampf(cap - _health_current, 0.0, amount)
	_health_current += restored
	_health_state["current"] = _health_current
	return restored


func dashing() -> bool:
	return flight != null and transition.phase == RearTransition.Phase.ACTIVE \
		and (_active_ticks - _dash_tick) * FIXED_DT < CombatFeel.DASH_TIME_S


func reticle_position() -> Vector3:
	var depth_ratio: float = RETICLE_DEPTH / PLAYER_DEPTH
	if flight != null:
		return Vector3(aim.x * depth_ratio, aim.y * depth_ratio, RETICLE_DEPTH)
	return Vector3(player_position.x * depth_ratio, player_position.y * depth_ratio, RETICLE_DEPTH)


func reticle_screen_position() -> Vector2:
	return projector.project(reticle_position())["screen"]


func simulation_state() -> Dictionary:
	var score_copy: Variant = _score_state
	if _score_state is Dictionary or _score_state is Array:
		score_copy = _score_state.duplicate(true)
	return {
		"elapsed": elapsed,
		"duration": duration,
		"distance": distance,
		"active_ticks": _active_ticks,
		"player": player_position,
		"reticle": reticle_position(),
		"reticle_screen": reticle_screen_position(),
		"score": score_copy,
		"health": _health_state.duplicate(true),
		"hit_cooldown": _hit_cooldown,
		"next_spawn": _next_spawn_time,
		"next_entity_id": _next_entity_id,
		"rng_state": _rng.state,
		"rail": rail_space.snapshot(),
		"entity_kinds": entity_kinds.duplicate(true),
		"phase": transition.phase,
	}


func _tick_session(dt: float) -> void:
	_active_ticks += 1
	elapsed = float(_active_ticks) * FIXED_DT
	distance += FORWARD_SPEED * dt
	_hit_cooldown = maxf(0.0, _hit_cooldown - dt)
	# Chase last tick's sight, then move the sight immediately. Hull collision
	# stays with the ship; a tap can line up a shot before the hull follows.
	var hull := Vector2(player_position.x, player_position.y)
	if flight != null:
		var pressed := flight._intent.dash
		if pressed and not _dash_down and (_active_ticks - _dash_tick) * dt >= CombatFeel.DASH_COOLDOWN_S:
			_dash_tick = _active_ticks
			_hit_cooldown = maxf(_hit_cooldown, CombatFeel.DASH_INVULN_S)
		_dash_down = pressed
	var speed := PLAYER_SPEED * (CombatFeel.DASH_SPEED_MULT if dashing() else 1.0)
	aim = (aim + _intent * speed * dt).clamp(-PLAYER_LIMITS, PLAYER_LIMITS)
	if flight == null:
		hull = aim
	else:
		hull = hull.lerp(flight.last_aim, 0.165 * (CombatFeel.DASH_SPEED_MULT if dashing() else 1.0))
		if hull.distance_squared_to(flight.last_aim) < 0.000001:
			hull = flight.last_aim
		flight.last_aim = aim
	player_position = Vector3(hull.x, hull.y, PLAYER_DEPTH)
	if flight != null:
		flight.step(self, _active_ticks - 1)
	elif elapsed + DT_EPSILON >= _next_spawn_time:
		_spawn_entity()
		_next_spawn_time += SPAWN_INTERVAL_S
	rail_space.step(dt, elapsed, _rng)
	# RailSpace can cull an off-axis actor itself. Retire its lookup entries
	# as well, so later weapon targeting never sees an orphaned target.
	if flight != null:
		for id: int in entity_kinds.keys():
			if rail_space.find_id(id) < 0:
				grazes.forget(id)
				entity_kinds.erase(id)
				flight.sprites.erase(id)
				flight.target_hp.erase(id)
				flight.hit_ticks.erase(id)
	if weapons != null:
		weapons.step(flight._intent, dt)
	_resolve_entities()
	if _active_ticks % SURVIVAL_SCORE_TICKS == 0:
		_add_score(SURVIVAL_SCORE)


func _spawn_entity(depth_offset: float = 0.0) -> void:
	var roll: int = _rng.randi_range(1, 100)
	var kind: StringName = &"drone"
	var accumulated: int = 0
	for candidate: StringName in ENTITY_DEFS:
		var def: Dictionary = ENTITY_DEFS[candidate]
		accumulated += int(def["weight"])
		if roll <= accumulated:
			kind = candidate
			break
	var def: Dictionary = ENTITY_DEFS[kind]
	var at := Vector3(_rng.randf_range(SPAWN_X_RANGE.x, SPAWN_X_RANGE.y),
		_rng.randf_range(SPAWN_Y_RANGE.x, SPAWN_Y_RANGE.y),
		_rng.randf_range(SPAWN_DEPTH.x, SPAWN_DEPTH.y) + depth_offset)
	var velocity := Vector3(_rng.randf_range(SPAWN_DRIFT_RANGE.x, SPAWN_DRIFT_RANGE.y),
		_rng.randf_range(SPAWN_DRIFT_RANGE.x, SPAWN_DRIFT_RANGE.y), -float(def["speed"]))
	var entity_id: int = _next_entity_id
	_next_entity_id += 1
	if rail_space.spawn(entity_id, at, velocity, float(def["radius"]), float(def["wander"])) >= 0:
		entity_kinds[entity_id] = kind


func _resolve_entities() -> void:
	var ids: PackedInt64Array = rail_space.ids.slice(0, rail_space.count)
	for entity_id: int in ids:
		var slot: int = rail_space.find_id(entity_id)
		if slot < 0:
			continue
		var at: Vector3 = rail_space.positions[slot]
		var kind: StringName = entity_kinds.get(entity_id, &"drone")
		if kind == &"sign":
			if at.z <= PLAYER_DEPTH:
				_despawn_entity(entity_id)
			continue
		if kind == &"guardian":
			continue
		var def: Dictionary = ENTITY_DEFS[kind]
		var touching := RailCollision.spheres_overlap(player_position, PLAYER_RADIUS, at, rail_space.radii[slot])
		if flight != null:
			touching = RailActorRules.contact(flight.sprites[entity_id], at, rail_space.radii[slot], player_position, PLAYER_RADIUS)
		if touching:
			if kind == &"pickup":
				_add_score(int(def["score"]))
			elif _hit_cooldown <= 0.0 and _health_current > 0.0:
				_health_current = maxf(0.0, _health_current - DAMAGE_PER_HIT)
				_health_state["current"] = _health_current
				_hit_cooldown = HIT_COOLDOWN_S
				if flight != null:
					flight.contact_effect(at, Color("ff735d"), false)
					EventBus.sound_requested.emit("shield_hit", 1.0)
			_despawn_entity(entity_id)
			continue
		if flight != null and weapons != null:
			grazes.observe(self, slot, _active_ticks)
		if at.z < PLAYER_DEPTH - float(def["radius"]) - PASS_DEPTH_MARGIN:
			if kind != &"pickup":
				_add_score(int(def["score"]))
			_despawn_entity(entity_id)


func _despawn_entity(entity_id: int) -> void:
	grazes.forget(entity_id)
	rail_space.despawn(entity_id)
	entity_kinds.erase(entity_id)
	if flight != null:
		flight.sprites.erase(entity_id)
		flight.target_hp.erase(entity_id)
		flight.hit_ticks.erase(entity_id)


func _add_score(points: int) -> void:
	_score_total += points
	if _score_state is Dictionary:
		var score: Dictionary = _score_state
		score["total"] = _score_total
		score["unbanked_mode_score"] = int(score.get("unbanked_mode_score", 0)) + points
	else:
		_score_state = _score_total


func _sync_presenter() -> void:
	if presenter == null:
		return
	presenter.health = int(_health_current)
	presenter.points = _score_total
	presenter.seconds = ceili(duration - elapsed)
	presenter.hit = _hit_cooldown
	presenter.weapons = weapons
	presenter.update_view(distance, player_position, reticle_screen_position(), transition.bank_pose,
		transition.camera_blend, rail_space, entity_kinds, reduced_motion)


static func _read_score_total(score_state: Variant) -> int:
	if score_state is Dictionary:
		return int((score_state as Dictionary).get("total", (score_state as Dictionary).get("value", 0)))
	return int(score_state)
