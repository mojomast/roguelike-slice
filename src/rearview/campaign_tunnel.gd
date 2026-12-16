class_name CampaignTunnel
extends RefCounted
## One sector's entry latch. Keep the actual side world alive and stopped;
## merge only the two fields the rail simulation can change.

const MODE := preload("res://src/rearview/rear_view_mode.tscn")
const Snapshot := preload("res://src/rearview/run_snapshot.gd")
const ROUTES := ["upper_reef", "maintenance", "storm_conduit"]

var mode: RearViewMode
var fork: RouteRuntime
var enter_at := INF
var level_id: StringName
var route := ""
var _seed: int
var _layer: CanvasLayer
var _sign: Label
var _camera: CameraRig
var _offset := Vector2.ZERO
var _zoom := 1.0
var _last_blend := -1.0


func arm(world: GameWorld, level: LevelDef, seed: int) -> void:
	if not CampaignFlight.LEVELS.data.has(String(level.id)):
		return
	var segment := level.stage.get_meta(&"typing_combat_segment", null) as TypingSegmentDef
	if segment == null:
		return
	level_id = level.id
	_seed = seed
	enter_at = maxf(segment.at_time, level.stage.typing_grace_time) + 1.0
	if level_id == &"level_1" and world.track != null:
		fork = RouteRuntime.new(CampaignFlight.FORK, level.track, world.ctx.rng.child("reef_fork"), world.sector_index)


func abort() -> void:
	if is_instance_valid(mode) and mode.weapons != null:
		mode.weapons.close()
	if _last_blend >= 0.0:
		if is_instance_valid(_camera):
			_camera.base_zoom = _zoom
			_camera.base_offset = _offset
		EventBus.tunnel_camera_changed.emit(0.0, false)
	_last_blend = -1.0
	_camera = null
	if is_instance_valid(_layer):
		_layer.hide()
		_layer.queue_free()
	_layer = null
	_sign = null
	mode = null
	fork = null
	enter_at = INF
	route = ""


func _overlay(world: GameWorld) -> void:
	if _layer == null:
		_layer = CanvasLayer.new()
		_layer.layer = 8
		world.add_child(_layer)


func _preview_fork(world: GameWorld) -> void:
	if world.track.distance < fork.signage_track_distance():
		return
	fork.step(world.track.distance, world.player.position.y)
	if _sign == null:
		_overlay(world)
		_sign = Label.new()
		_sign.position = Vector2(480, 94)
		_sign.add_theme_color_override("font_color", Palette.GOLD)
		_sign.add_theme_constant_override("outline_size", 6)
		_layer.add_child(_sign)
	_sign.text = "TUNNEL  /  MOVE UP OR DOWN  /  " + ROUTES[fork.preview_option_index].replace("_", " ").to_upper()
	if fork.choice_locked:
		_sign.queue_free()
		_sign = null


func step(world: GameWorld) -> bool:
	if mode == null:
		if enter_at == INF or world.finished or not world.controller.alive or world.typing.is_active() or world.typing.modal_open:
			return false
		if fork != null and not fork.choice_locked:
			_preview_fork(world)
		if world.director.time < enter_at or world.overdrive.active_ticks > 0:
			return false
		enter_at = INF
		_enter(world)
	var pilot := world.controller
	var intent := PlayerIntent.new()
	if pilot.intent_source is Autopilot:
		# The side-view pilot sees only the frozen side field. Sweep the rail
		# instead, crossing centre between the guardian's aimed volleys.
		var target := _safe_target()
		var delta := target - mode.aim
		intent.move = Vector2(delta.x, -delta.y).limit_length(GameWorld.DT * mode.PLAYER_SPEED) / (GameWorld.DT * mode.PLAYER_SPEED)
		intent.fire = true
		intent.charge = true
		if mode.flight._parry_cooldown == 0:
			for slot in mode.rail_space.count:
				var id := mode.rail_space.ids[slot]
				if mode.flight.sprites.get(id) == "shot_reflectable" and mode.rail_space.positions[slot].distance_to(mode.player_position) < 2.6:
					intent.parry = true
					break
	elif pilot.intent_source != null:
		intent = pilot.intent_source.read(world.ctx, false)
	pilot.last_intent = intent
	mode.flight.steer(mode, intent)
	mode.step(GameWorld.DT)
	_move_camera(world.player.position)
	if mode.is_finished():
		var result: Dictionary = mode.finish()
		var chosen := mode.flight.route
		abort()
		route = chosen
		world.return_from_tunnel(result)
	return true


func _safe_target() -> Vector2:
	var rail := mode.rail_space
	var target := Vector2(0.55 * sin(mode.elapsed * 1.7), 0.32 * cos(mode.elapsed * 1.7))
	# Project approaching hazards onto the hull plane. Move sideways out of
	# their path before committing to another attack pass.
	for i in rail.count:
		var velocity := rail.velocities[i]
		if velocity.z >= 0.0 or mode.entity_kinds[rail.ids[i]] == &"sign":
			continue
		var eta := (mode.PLAYER_DEPTH - rail.positions[i].z) / velocity.z
		if eta < -0.45 or eta > 0.88:
			continue
		var at := rail.positions[i] + velocity * eta
		var radius := mode.PLAYER_RADIUS + rail.radii[i] + 0.36
		var centre := Vector2(at.x, at.y)
		if target.distance_to(centre) < radius or mode.aim.distance_to(centre) < radius:
			var away := (mode.aim - centre).normalized()
			if absf(away.x) < 0.35 or absf(centre.y + away.y * radius) > mode.PLAYER_LIMITS.y:
				away = Vector2.LEFT if centre.x > 0.0 else Vector2.RIGHT
			target = centre + away * radius
	return target.clamp(-mode.PLAYER_LIMITS, mode.PLAYER_LIMITS)


func _move_camera(ship: Vector2) -> void:
	var t := mode.transition.camera_blend
	if t == _last_blend:
		return
	_last_blend = t
	EventBus.tunnel_camera_changed.emit(t, mode.reduced_motion)
	if mode.reduced_motion or not is_instance_valid(_camera):
		return
	var centre := RearViewMode.VIEWPORT_SIZE * 0.5
	var focus := smoothstep(0.0, 0.76, t)
	_camera.base_zoom = lerpf(_zoom, 2.85, t * t)
	_camera.base_offset = _offset.lerp(ship - centre, focus)
	mode.presenter.side_anchor = centre + (ship - centre - _camera.base_offset) * _camera.base_zoom


func _enter(world: GameWorld) -> void:
	_overlay(world)
	_camera = world.camera_rig()
	if _camera != null:
		_zoom = _camera.base_zoom
		_offset = _camera.base_offset
	if _sign != null:
		_sign.queue_free()
		_sign = null
	var pilot := world.controller
	var rack := world.weapon_rack
	world.feel.kit.cancel_charge(&"tunnel")
	var state := Snapshot.new({
		"weapon_slots": rack.to_snapshot() if rack != null else [],
		"fusion": pilot.weapons.fusion.essences(),
		"health": {"current": world.lives + pilot.shield_hp, "shield": pilot.shield_hp},
		"score": world.score.score, "inventory": pilot.receiver.bar.levels,
		"persistent_modifiers": world.ctx.rules.values, "run_seed": _seed,
		"cooldowns": {"swap": rack.cooldown if rack != null else 0.0},
		"music_position": world.ctx.time,
	})
	mode = MODE.instantiate() as RearViewMode
	mode.flight = CampaignFlight.new(level_id, _seed)
	if fork != null and fork.choice_locked:
		mode.flight.preferred = ROUTES[fork.chosen_option_index]
	if world.get_meta(&"typing_branch", false):
		mode.flight.preferred = "upper_reef"
		world.remove_meta(&"typing_branch")
	mode.reduced_motion = Settings.reduced_motion()
	_layer.add_child(mode)
	mode.begin(state, _seed, mode.flight.plan.duration_seconds)
	mode.weapons = RailWeapons.new()
	mode.weapons.bind(world, mode)
