class_name HorizontalArchetypeSpace
extends ArchetypeSpace
## Side-view adapter. Reflection rows exist only after CombatKit removed the
## authoritative hostile projectile. Targets and damage use real Hitboxes.

const MAX_ROWS := 64
const MAX_INCOMING_IDS := 128

var _world: GameWorld
var _view: ArchetypeWeaponView
var _incoming: Array[Dictionary] = []
var _incoming_ids: Array[int] = []
var _capture_positions: Dictionary = {}
var _targets: Array[Dictionary] = []
var _mirror_def: BulletDef
var _lance_def: BulletDef
var _echo_def: BulletDef
var operations := HorizontalArchetypeOperations.new()
var _previous_position := Vector2.ZERO
var _has_previous := false


func setup(world: GameWorld, parent: Node2D) -> void:
	_world = world
	operations.world = world
	_view = ArchetypeWeaponView.new()
	parent.add_child(_view)
	_mirror_def = CombatKit.PLAYER_SHOT.duplicate() as BulletDef
	_mirror_def.id = &"mirror_counter"
	_mirror_def.sprite_key = ArchetypeWeaponView.MIRROR_SHARD_KEY
	_mirror_def.visual_size = Vector2(22, 22)
	_lance_def = _mirror_def.duplicate() as BulletDef
	_lance_def.id = &"mirror_lance"
	_lance_def.pierce = true
	_lance_def.visual_size = Vector2(48, 14)
	_echo_def = CombatKit.PLAYER_SHOT.duplicate() as BulletDef
	_echo_def.id = &"chrono_echo"
	_echo_def.lifetime = 1.5


func origin() -> Vector2:
	if _world == null or _world.player == null:
		return Vector2.ZERO
	return _world.player.global_position + Vector2(26, 0)


func aim() -> Vector2:
	return Vector2.RIGHT


func source_id() -> int:
	return _world.player.get_instance_id() if _world != null and _world.player != null else 0


func targets() -> Array[Dictionary]:
	_targets.clear()
	if _world == null:
		return _targets
	for entity in _world.ctx.enemies:
		if entity == null or entity.dead:
			continue
		for node in entity.get_components(Hitbox):
			var hitbox := node as Hitbox
			var health := hitbox.health()
			if health != null and hitbox.is_damageable():
				_targets.append({"id": hitbox.get_instance_id(), "pos": hitbox.global_position,
					"hp": health.hp, "serial": entity.serial})
	_targets.sort_custom(_target_before)
	if _targets.size() > MAX_ROWS:
		_targets.resize(MAX_ROWS)
	return _targets


static func _target_before(a: Dictionary, b: Dictionary) -> bool:
	var serial_a := int(a.get("serial", 0))
	var serial_b := int(b.get("serial", 0))
	return a.get("id", 0) < b.get("id", 0) if serial_a == serial_b else serial_a < serial_b


func record_reflection(fact: Dictionary) -> void:
	var projectile_id := int(fact.get("id", 0))
	if projectile_id <= 0 or _incoming_ids.has(projectile_id) or _incoming.size() >= MAX_ROWS:
		return
	_incoming_ids.append(projectile_id)
	if _incoming_ids.size() > MAX_INCOMING_IDS:
		_incoming_ids.pop_front()
	_incoming.append(fact.duplicate(true))
	_capture_positions[projectile_id] = fact.get("pos", origin())
	if _capture_positions.size() > MAX_INCOMING_IDS:
		_capture_positions.erase(_capture_positions.keys()[0])


func take_incoming() -> Array[Dictionary]:
	var out := _incoming
	_incoming = []
	return out


func tick(dt: float) -> void:
	if _view != null:
		_view.tick(dt, origin(), aim())


func projectiles() -> Array[Dictionary]:
	return operations.projectiles()


func take_graze_facts() -> Array[Dictionary]:
	return operations.take_grazes()


func context_facts() -> Dictionary:
	var at := origin()
	var previous := _previous_position if _has_previous else at
	_previous_position = at
	_has_previous = true
	var hitbox := _world.controller.hitbox
	return {"previous_position": previous, "dashing": _world.controller.dash_time > 0.0,
		"hull_position": _world.player.global_position, "player_radius": hitbox.radius,
		"gore_enabled": Settings.instance().gore_intensity > 0}


func reset_context() -> void:
	if _view != null:
		_view.clear_contacts()
	_has_previous = false
	operations.grazes.clear()
	_incoming.clear()


func apply_region_damage(event: EffectEvent, shape: StringName) -> Array[Dictionary]:
	var outcomes := operations.region(event, shape, targets())
	if _view != null:
		_view.contacts.region(event, shape, outcomes)
	return outcomes


func heal_player(event: EffectEvent) -> Dictionary:
	return operations.heal(event)


func apply_target_impulse(id: int, delta: Vector2) -> bool:
	return operations.target_impulse(id, delta)


func nudge_projectile(id: int, delta: Vector2) -> bool:
	return operations.nudge(id, delta)


func remove_projectile(id: int, reason: StringName) -> bool:
	return operations.remove(id, reason)


func capture_projectile(id: int, cause: Dictionary) -> bool:
	return operations.capture(id, cause)


func hold_projectile(id: int, at: Vector2) -> bool:
	return operations.hold(id, at)


func release_projectile(id: int, at: Vector2, velocity: Vector2,
		damage: float, cause: Dictionary) -> bool:
	return operations.release(id, at, velocity, damage, cause)


func spawn_output(output: Dictionary, event: EffectEvent, cause_id: int) -> bool:
	var kind := StringName(String(output.get("kind", "")))
	if kind in [&"beam", &"sunline", &"shockwave"]:
		return _view != null and _view.spawn(cause_id, output)
	if kind not in [&"mirror_counter", &"mirror_echo", &"mirror_lance", &"echo_shot"]:
		return false
	if _world == null:
		return false
	var cause := {
		"cause_id": cause_id,
		"slot": int(event.payload.get("slot", 0)),
		"event": event,
		"archetype_id": event.archetype_id,
		"effect_id": kind,
	}
	IdentityLaunch.attach(cause, output)
	var definition := _lance_def if kind == &"mirror_lance" else _mirror_def
	if kind == &"echo_shot":
		definition = _echo_def
	return _world.bullets.spawn_attributed(definition, output.get("pos", origin()),
		output.get("vel", Vector2.ZERO), BulletField.Team.PLAYER,
		maxf(0.0, float(output.get("damage", 0.0))), cause)


func apply_damage(event: EffectEvent) -> Dictionary:
	var hitbox := instance_from_id(event.target_id) as Hitbox
	if hitbox == null or not operations.owns_hitbox(hitbox):
		return {"accepted": false, "killed": false, "contact": false,
			"damage": 0.0, "overkill": 0.0, "target_id": event.target_id}
	var outcome := _world.damage_archetype(hitbox, event)
	if _view != null:
		_view.contacts.direct(event, outcome)
	return outcome


func note_root_kill(result: Dictionary, launch: Dictionary) -> void:
	if _world != null and _world.controller != null:
		_world.controller.weapons.weave_sim.note_accepted_kill(_world.ctx, result.native_position,
			launch.plan, result.overkill)


func sync_construct(cause_id: int, descriptor: Dictionary) -> bool:
	return _view != null and _view.sync_construct(cause_id, descriptor)


func present(event: EffectEvent) -> void:
	if _view == null:
		return
	var at := origin()
	if event.effect_id == &"mirror_capture":
		var projectile_id := int(event.payload.get("projectile_id", 0))
		at = _capture_positions.get(projectile_id, at) as Vector2
	_view.present(event, at)


func erase_output(cause_id: int, reason: StringName) -> void:
	if _view != null:
		_view.erase(cause_id)
	for id: int in operations.held.keys():
		var metadata := operations.held[id]["cause"] as Dictionary
		if int(metadata.get("cause_id", 0)) == cause_id:
			operations.held.erase(id)
	if not is_instance_valid(_world) or not is_instance_valid(_world.bullets) \
			or _world.bullets.pools.is_empty():
		return
	var pool := _world.bullets.pools[BulletField.Team.PLAYER]
	for index in range(pool.count - 1, -1, -1):
		var cause := pool.causes[index] as Dictionary
		if int(cause.get("cause_id", 0)) == cause_id:
			pool.remove(index, reason)


func close(_reason: StringName) -> void:
	reset_context()
	operations.clear()
	_incoming.clear()
	_incoming_ids.clear()
	_capture_positions.clear()
	if _view != null:
		_view.clear()
