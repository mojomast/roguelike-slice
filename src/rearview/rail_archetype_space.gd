class_name RailArchetypeSpace
extends ArchetypeSpace
## One bind-fixed Vector2 frame: forward/lateral span the behaviour plane and
## positions are relative to the entry hull, never recentred on later ticks.
## Native 3D segment checks veto off-plane targets. Damage stays CampaignFlight.

const MAX_ROWS := 64
const MAX_INCOMING_IDS := 128

var _r: RailWeapons
var operations := RailArchetypeOperations.new()
var _last_origin := Vector2.ZERO
var _sampled := false
var _incoming: Array[Dictionary] = []
var _incoming_ids: Array[int] = []
var _capture_positions: Dictionary = {}
var _targets: Array[Dictionary] = []
var _reflection_namespace := 0
var _reference := Vector3.ZERO
var _origin := Vector3.ZERO
var _forward := Vector3.BACK
var _lateral := Vector3.RIGHT
var _beam_valid := false
var _beam_from := Vector3.ZERO
var _beam_to := Vector3.ZERO
var _beam_width := 0.0


func setup(runtime: RailWeapons) -> void:
	_r = runtime
	operations.setup(self, runtime)
	# Keep even the very first tunnel disjoint from side projectile serials.
	var rack := _r.world.weapon_rack
	var epoch := rack.mechanic_tick if rack != null else _r.world.ctx.tick
	_reflection_namespace = (1 << 48) + epoch * 1000000
	_reference = _r.mode.player_position
	_origin = _reference
	_forward = _r.space.direction(_reference)
	_lateral = RailWeaponSpace.side(_forward)
	_beam_valid = false


func origin() -> Vector2:
	_refresh_origin()
	return _flatten(_origin)


func aim() -> Vector2:
	if _r == null or _r.mode == null:
		return Vector2.RIGHT
	_refresh_origin()
	var offset := _r.mode.reticle_position() - _origin
	var result := Vector2(offset.dot(_forward), offset.dot(_lateral))
	return result.normalized() if result.length_squared() > 0.0 else Vector2.RIGHT


func source_id() -> int:
	if _r != null and _r.world != null and _r.world.player != null:
		return _r.world.player.get_instance_id()
	return 0


func tick(_dt: float) -> void:
	_refresh_origin()


func context_facts() -> Dictionary:
	if _r == null:
		return {}
	var at := origin()
	var previous := _last_origin if _sampled else at
	_last_origin = at
	_sampled = true
	var end := _origin + _r.space.direction(_origin) * 2000.0 * RailWeaponSpace.UNITS
	var target := int(_r.space.first(_origin, end, 0.0, _r.space.empty, false, false).id)
	return {"previous_position": previous, "hull_position": at, "dashing": _r.mode.dashing(),
		"player_radius": RearViewMode.PLAYER_RADIUS / RailWeaponSpace.UNITS,
		"target_id": maxi(0, target), "gore_enabled": Settings.instance().gore_intensity > 0}


func reset_context() -> void:
	_sampled = false
	if _r != null and _r.mode != null:
		_r.mode.grazes.drain()


func projectiles() -> Array[Dictionary]:
	return operations.projectiles()


func take_graze_facts() -> Array[Dictionary]:
	return operations.grazes()


func apply_region_damage(event: EffectEvent, shape: StringName) -> Array[Dictionary]:
	return operations.region(event, shape)


func heal_player(event: EffectEvent) -> Dictionary:
	return operations.heal(event)


func apply_target_impulse(id: int, delta: Vector2) -> bool:
	return operations.target_impulse(id, delta)


func nudge_projectile(id: int, delta: Vector2) -> bool:
	return operations.nudge(id, delta)


func remove_projectile(id: int, _reason: StringName) -> bool:
	return operations.remove(id)


func capture_projectile(id: int, cause: Dictionary) -> bool:
	return operations.capture(id, cause)


func hold_projectile(id: int, at: Vector2) -> bool:
	return operations.hold(id, at)


func release_projectile(id: int, at: Vector2, velocity: Vector2,
		damage: float, cause: Dictionary) -> bool:
	return operations.release(id, at, velocity, damage, cause)


## Called after behaviour input and before the executor drains accepted events.
## The behaviour's live line is the only steering/cooldown model; primitives and
## native contact geometry are two read-only views of that exact state.
func sync() -> void:
	_refresh_origin()
	_beam_valid = false
	if _r == null or _r.world == null or _r.world.weapon_rack == null:
		return
	var executor := _r.world.controller.weapons.archetype_executor
	var solar := executor.behaviour_for(_r.world.weapon_rack.active) as SolarLanceBehaviour
	var line: Dictionary = solar._beam if solar != null else {}
	if not line.is_empty():
		var direction := line.get("aim", Vector2.RIGHT) as Vector2
		var length := maxf(0.0, float(line.get("length", 0.0)))
		# The shared plane omits height. A live hull-mounted beam retains that
		# native axis; stationary sunlines retain their original launch height.
		_beam_from = _origin
		_beam_to = _beam_from + _lift_vector(direction).normalized() * length * RailWeaponSpace.UNITS
		_beam_width = maxf(1.0, float(line.get("width", 1.0))) * RailWeaponSpace.UNITS
		_beam_valid = true
	for primitive in _r.effects.live:
		var cause: Dictionary = primitive.get("cause", {})
		if cause.get("archetype_id", &"") != &"solar_lance" \
				or cause.get("effect_id", &"") != &"beam":
			continue
		if _beam_valid:
			primitive.from = _beam_from
			primitive.position = _beam_from
			primitive.to = _beam_to
			primitive.width = _beam_width
			cause["aim"] = line.get("aim", Vector2.RIGHT)
			cause["length"] = float(line.get("length", 0.0))
	# Sunlines intentionally keep their launch primitive: their behaviour rows
	# have absolute bind-frame positions and never track the later hull/reticle.


func targets() -> Array[Dictionary]:
	_targets.clear()
	if _r == null or _r.mode == null or _r.mode.flight == null:
		return _targets
	for id in _r.space.ids:
		if _targets.size() >= MAX_ROWS:
			break
		if not _r.space.exists(id):
			continue
		var hp := float(_r.mode.flight.target_hp.get(id, 0.0))
		if hp <= 0.0:
			continue
		_targets.append({"id": id, "pos": _flatten(_r.space.position(id)), "hp": hp})
	return _targets


func record_reflection(fact: Dictionary) -> void:
	var projectile_id := int(fact.get("id", 0))
	if projectile_id <= 0 or _incoming_ids.has(projectile_id) or _incoming.size() >= MAX_ROWS:
		return
	_refresh_origin()
	var row := fact.duplicate(true)
	row["id"] = projectile_id + _reflection_namespace
	if fact.has("rail_pos"):
		row["pos"] = _flatten(fact.get("rail_pos", _origin) as Vector3)
	if fact.has("rail_vel"):
		row["vel"] = _flatten_vector(fact.get("rail_vel", Vector3.ZERO) as Vector3) / RailWeaponSpace.UNITS
	_incoming_ids.append(projectile_id)
	if _incoming_ids.size() > MAX_INCOMING_IDS:
		_incoming_ids.pop_front()
	if _r != null and RailWeaponFire.bank_reflection(_r, row):
		return
	_incoming.append(row)
	_capture_positions[int(row["id"])] = row.get("pos", Vector2.ZERO)
	if _capture_positions.size() > MAX_INCOMING_IDS:
		_capture_positions.erase(_capture_positions.keys()[0])


func take_incoming() -> Array[Dictionary]:
	var out := _incoming
	_incoming = []
	return out


func spawn_output(output: Dictionary, event: EffectEvent, cause_id: int) -> bool:
	if _r == null:
		return false
	_refresh_origin()
	var kind := StringName(String(output.get("kind", "")))
	if kind == &"beam" or kind == &"sunline":
		return _spawn_beam(output, event, cause_id, kind)
	if kind == &"shockwave":
		return sync_construct(cause_id, output)
	if kind not in [&"mirror_counter", &"mirror_echo", &"mirror_lance", &"echo_shot"]:
		return false
	var at := _mounted(output.get("pos", origin()) as Vector2)
	var p := _r.bullets.acquire(&"bullet", at)
	if p.is_empty():
		return false
	p.bullet = CombatKit.PLAYER_SHOT
	p.velocity = _lift_vector(output.get("vel", Vector2.ZERO) as Vector2) * RailWeaponSpace.UNITS
	p.direction = _forward
	p.side = _lateral
	p.up = _forward.cross(_lateral).normalized()
	p.damage = maxf(0.0, float(output.get("damage", 0.0)))
	p.life = maxf(0.0, float(output.get("ttl", 1.5)))
	p.pierce = int(output.get("pierce", 1000000 if bool(output.get("piercing", false)) else 0))
	p.radius = maxf(5.0, float(output.get("width", 10.0)) * 0.5) * RailWeaponSpace.UNITS
	p.size = Vector2(48, 14) * RailWeaponSpace.UNITS if kind == &"mirror_lance" \
		else Vector2(22, 22) * RailWeaponSpace.UNITS
	p.asset_key = CombatKit.PLAYER_SHOT.sprite_key if kind == &"echo_shot" else ArchetypeWeaponView.MIRROR_SHARD_KEY
	p.color = Palette.GOLD if kind == &"mirror_lance" else Palette.PLAYER_ACCENT
	p.cause = _cause(output, event, cause_id, kind)
	return true


func apply_damage(event: EffectEvent) -> Dictionary:
	var rejected := _rejected(event.target_id)
	if _r == null or _r.mode == null or _r.mode.flight == null or event.damage <= 0.0 or event.cosmetic_only:
		return rejected
	var flight := _r.mode.flight
	var id := event.target_id
	if not _r.space.damageable(id) or not flight.target_hp.has(id) \
			or not _native_geometry_accepts(event, id):
		return rejected
	var before := float(flight.target_hp[id])
	var native_position := _r.space.position(id)
	var position := _flatten(native_position)
	var submitted := event.damage * _r.rules.f("damage_mult")
	if not flight.damage_target(_r.mode, id, submitted):
		return rejected
	var after := float(flight.target_hp.get(id, 0.0))
	var effective := maxf(0.0, before - after)
	if effective <= 0.0:
		return rejected
	event.payload["position"] = position
	event.payload["contact_pos"] = event.payload.get("contact", position)
	event.payload["death_pos"] = position
	_r.hits_landed += 1
	_r.damage_dealt += effective
	return {"accepted": true, "killed": after <= 0.0, "contact": true,
		"native_position": native_position,
		"damage": effective, "overkill": maxf(0.0, submitted - before), "target_id": id}


func note_root_kill(result: Dictionary, launch: Dictionary) -> void:
	_r.layers.note_accepted_kill(_r, result.native_position, launch.plan, result.overkill,
		launch.get("look", {}))


func sync_construct(cause_id: int, descriptor: Dictionary) -> bool:
	if _r == null or cause_id <= 0:
		return false
	var index := _r.effects.construct_index(cause_id)
	if bool(descriptor.get("retired", false)):
		if index >= 0:
			# Release transfers the cause to a real projectile. Retiring the
			# orbit's visual must not also erase the freshly launched shot.
			_r.effects.live[index].cause = {}
			_r.effects.release(index)
		return true
	var kind := StringName(descriptor.get("kind", &""))
	if kind not in [&"well_spawn", &"prism", &"anchor", &"orbit", &"orbital_construct", &"plane_telegraph", &"shockwave"]:
		return false
	var at := _mounted(HorizontalArchetypeOperations.vec(descriptor.get("pos")))
	var p := _r.effects.live[index] if index >= 0 else _r.effects.acquire(&"construct", at)
	if p.is_empty():
		return false
	if index < 0:
		p.cause = {"cause_id": cause_id, "effect_id": kind}
		p.life = INF # Only executor expiry/retirement owns these records.
	p.position = at
	p.from = at
	p.to = _mounted(HorizontalArchetypeOperations.vec(descriptor.end)) if descriptor.has("end") else at
	p.radius = maxf(1.0, float(descriptor.get("radius", 6.0))) * RailWeaponSpace.UNITS
	p.width = maxf(1.0, float(descriptor.get("width", 3.0))) * RailWeaponSpace.UNITS
	p.color = Palette.GOLD if kind in [&"prism", &"orbit", &"plane_telegraph"] else Palette.PLAYER_ACCENT
	return true


func present(event: EffectEvent) -> void:
	if _r == null or event.effect_id != &"mirror_capture":
		return
	var projectile_id := int(event.payload.get("projectile_id", 0))
	var at := _lift(_capture_positions.get(projectile_id, Vector2.ZERO) as Vector2)
	var p := _r.effects.acquire(&"burst", at)
	if p.is_empty():
		return
	p.life = 0.28
	p.radius = 16.0 * RailWeaponSpace.UNITS
	p.asset_key = ArchetypeWeaponView.MIRROR_SHARD_KEY
	p.color = Palette.PLAYER_ACCENT


func erase_output(cause_id: int, reason: StringName) -> void:
	if _r == null or cause_id <= 0:
		return
	operations.erase(cause_id)
	for pool in [_r.bullets, _r.effects]:
		for index in range(pool.live.size() - 1, -1, -1):
			var cause: Dictionary = pool.live[index].get("cause", {})
			if int(cause.get("cause_id", 0)) == cause_id:
				pool.release(index, reason)


func close(reason: StringName) -> void:
	reset_context()
	if _r != null:
		for pool: RailWeaponPool in [_r.bullets, _r.effects]:
			for i in range(pool.live.size() - 1, -1, -1):
				if int(pool.live[i].cause.get("cause_id", 0)) > 0:
					pool.release(i, reason)
	operations.clear()
	_incoming.clear()
	_incoming_ids.clear()
	_capture_positions.clear()
	_targets.clear()
	_beam_valid = false


func _spawn_beam(output: Dictionary, event: EffectEvent, cause_id: int,
		kind: StringName) -> bool:
	var at := _mounted(output.get("pos", Vector2.ZERO) as Vector2)
	var direction := output.get("direction", Vector2.RIGHT) as Vector2
	var p := _r.effects.acquire(&"beam", at)
	if p.is_empty():
		return false
	var cause := _cause(output, event, cause_id, kind)
	cause["aim"] = direction.normalized() if direction.length_squared() > 0.0 else Vector2.RIGHT
	cause["length"] = maxf(0.0, float(output.get("length", 0.0)))
	cause["overload"] = bool(output.get("overload", false))
	p.cause = cause
	p.from = at
	p.to = at + _lift_vector(direction).normalized() * float(cause["length"]) * RailWeaponSpace.UNITS
	p.width = maxf(1.0, float(output.get("width", 1.0))) * RailWeaponSpace.UNITS
	p.life = maxf(0.0, float(output.get("ttl", 0.0)))
	p.continuous = true
	p.asset_key = ArchetypeWeaponView.SOLAR_BEAM_KEY
	p.color = Palette.GOLD if bool(cause["overload"]) else Palette.PLAYER_ACCENT
	if kind == &"beam":
		_beam_from = p.from
		_beam_to = p.to
		_beam_width = p.width
		_beam_valid = true
	return true


func _native_geometry_accepts(event: EffectEvent, target_id: int) -> bool:
	if event.archetype_id != &"solar_lance":
		return true
	var at := _r.space.position(target_id)
	if event.effect_id == &"beam":
		return _beam_valid and _point_near_segment(at, _beam_from, _beam_to, _beam_width)
	if event.effect_id != &"sunline":
		return false
	for primitive in _r.effects.live:
		var cause: Dictionary = primitive.get("cause", {})
		if cause.get("archetype_id", &"") == &"solar_lance" \
				and cause.get("effect_id", &"") == &"sunline" \
				and _point_near_segment(at, primitive.from, primitive.to, float(primitive.width)):
			return true
	return false


static func _point_near_segment(at: Vector3, start: Vector3, end: Vector3,
		width: float) -> bool:
	var segment := end - start
	var length := segment.length()
	var direction := segment / length if length > RailWeaponSpace.EPSILON else Vector3.BACK
	var along := clampf((at - start).dot(direction), 0.0, length)
	var closest := start + direction * along
	var radius := maxf(0.0, width) * 0.5
	return at.distance_squared_to(closest) <= radius * radius \
		+ SolarLanceBehaviour.EPSILON * RailWeaponSpace.UNITS * RailWeaponSpace.UNITS


func _cause(output: Dictionary, event: EffectEvent, cause_id: int,
		kind: StringName) -> Dictionary:
	var identity := event.archetype_id
	if identity == &"" and kind in [&"beam", &"sunline"]:
		identity = SolarLanceBehaviour.ARCHETYPE_ID
	var cause := {"cause_id": cause_id, "slot": int(event.payload.get("slot", 0)),
		"event": event, "archetype_id": identity, "effect_id": kind,
		"source_id": int(output.get("source_id", source_id()))}
	IdentityLaunch.attach(cause, output)
	return cause


func _refresh_origin() -> void:
	if _r != null and _r.mode != null:
		_origin = _r.mode.player_position


func _flatten(at: Vector3) -> Vector2:
	return _flatten_vector(at - _reference) / RailWeaponSpace.UNITS


func _flatten_vector(vector: Vector3) -> Vector2:
	return Vector2(vector.dot(_forward), vector.dot(_lateral))


func _lift(vector: Vector2) -> Vector3:
	return _reference + _lift_vector(vector) * RailWeaponSpace.UNITS


func _mounted(vector: Vector2) -> Vector3:
	return _origin + _lift_vector(vector - _flatten(_origin)) * RailWeaponSpace.UNITS


func _lift_vector(vector: Vector2) -> Vector3:
	return RailWeaponSpace.lift(vector, _forward, _lateral)


static func _rejected(target_id: int) -> Dictionary:
	return {"accepted": false, "killed": false, "contact": false,
		"damage": 0.0, "overkill": 0.0, "target_id": target_id}
