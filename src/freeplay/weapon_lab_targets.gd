class_name WeaponLabTargets
extends RefCounted
## Bounded freeplay range scenarios. Targets are real Enemy entities and
## incoming shots are real reflectable ProjectileClass.REFLECTABLE enemy rounds
## spawned through GameWorld/BulletField, so damage and parry facts come from
## the production systems.

const DART: EnemyDef = preload("res://data/enemies/dart.tres")
const ROUND: BulletDef = preload("res://data/bullets/enemy_round.tres")
const SCENARIO_DURABLE := &"durable"
const SCENARIO_GROUP := &"group"
const SCENARIO_REFLECT := &"reflect"
const SCENARIO_EMPTY := &"empty"
const SCENARIOS: Array[StringName] = [SCENARIO_DURABLE, SCENARIO_GROUP, SCENARIO_REFLECT, SCENARIO_EMPTY]
const TARGET_META := &"weapon_lab_target"

const DURABLE_HP := 1200.0
const GROUP_HP := 12.0
const DURABLE_POS := Vector2(600, 360)
const GROUP_POSITIONS: Array[Vector2] = [Vector2(600, 280), Vector2(600, 360), Vector2(600, 440)]
const REFLECT_POS := Vector2(600, 360)
const MAX_TARGETS := 3
const MAX_INCOMING := 3
const GROUP_RESPAWN_S := 1.25
const REFLECT_FIRST_S := 0.55
const REFLECT_SPAWN_S := 1.5
const REFLECT_SPAWN_DISTANCE := 190.0
const REFLECT_SPEED := 110.0

var world: GameWorld
var scenario: StringName = SCENARIO_DURABLE
var tick_count := 0
var spawns := 0
var incoming_shots := 0

var _targets: Array[Entity] = []
var _homes: Array[Vector2] = []
var _group_timers: Array[float] = [0.0, 0.0, 0.0]
var _shot_timer := REFLECT_FIRST_S


func setup(p_world: GameWorld) -> void:
	world = p_world
	reset()


func set_scenario(id: StringName) -> bool:
	if not SCENARIOS.has(id):
		return false
	scenario = id
	reset()
	return true


func scenario_name(id: StringName) -> String:
	match id:
		SCENARIO_GROUP:
			return "Respawn group"
		SCENARIO_REFLECT:
			return "Reflect shots"
		SCENARIO_EMPTY:
			return "Empty range"
		_:
			return "Durable target"


func clear() -> void:
	for entity in _targets:
		if entity == null or not is_instance_valid(entity):
			continue
		if world != null and world.ctx != null:
			world.ctx.enemies.erase(entity)
		if not entity.dead:
			entity.despawn()
	_targets.clear()
	_homes.clear()
	if world != null and world.bullets != null:
		world.bullets.clear(BulletField.Team.ENEMY)
	_group_timers.assign([0.0, 0.0, 0.0])
	_shot_timer = REFLECT_FIRST_S


func reset() -> void:
	clear()
	if world == null:
		return
	_spawn_for_scenario(0.0)


func tick(dt: float) -> void:
	if world == null:
		return
	tick_count += 1
	_prune()
	_spawn_for_scenario(maxf(dt, 0.0))
	if scenario == SCENARIO_REFLECT and world.bullets != null:
		_shot_timer -= maxf(dt, 0.0)
		if _shot_timer <= 0.0:
			_shot_timer = REFLECT_SPAWN_S
			if world.bullets.count(BulletField.Team.ENEMY) < MAX_INCOMING:
				_spawn_incoming()


func live_targets() -> Array[Entity]:
	_prune()
	var out: Array[Entity] = []
	out.assign(_targets)
	return out


func live_count() -> int:
	return live_targets().size()


func incoming_count() -> int:
	if world == null or world.bullets == null:
		return 0
	return world.bullets.count(BulletField.Team.ENEMY)


func _spawn_for_scenario(dt: float) -> void:
	match scenario:
		SCENARIO_EMPTY:
			return
		SCENARIO_GROUP:
			_tick_group(dt)
		SCENARIO_REFLECT:
			if _targets.is_empty():
				_spawn_target(REFLECT_POS, DURABLE_HP)
		_:
			if _targets.is_empty():
				_spawn_target(DURABLE_POS, DURABLE_HP)


func _tick_group(dt: float) -> void:
	var occupied := {}
	for i in _targets.size():
		var home := _homes[i]
		for slot in GROUP_POSITIONS.size():
			if home.distance_squared_to(GROUP_POSITIONS[slot]) < 1.0:
				occupied[slot] = true
	for slot in GROUP_POSITIONS.size():
		if occupied.has(slot):
			continue
		_group_timers[slot] = maxf(0.0, _group_timers[slot] - dt)
		if _group_timers[slot] > 0.0:
			continue
		if _targets.size() >= MAX_TARGETS:
			break
		_spawn_target(GROUP_POSITIONS[slot], GROUP_HP)
		_group_timers[slot] = GROUP_RESPAWN_S


func _spawn_target(at: Vector2, hp: float) -> Entity:
	if world == null or _targets.size() >= MAX_TARGETS:
		return null
	world.spawn_extra(DART, at)
	if world.ctx.enemies.is_empty():
		return null
	var entity := world.ctx.enemies[world.ctx.enemies.size() - 1] as Entity
	if entity == null:
		return null
	# spawn_extra may push the target away from the ship; the range fixes it.
	entity.position = at
	entity.set_meta(TARGET_META, true)
	var mover := entity.get_component(Mover) as Mover
	if mover != null:
		mover.held = true
	var hitbox := entity.get_component(Hitbox) as Hitbox
	if hitbox != null:
		hitbox.contact_damage = false
		hitbox.sync()
	var health := entity.health()
	if health != null:
		health.max_hp = hp
		health.hp = hp
	_targets.append(entity)
	_homes.append(at)
	spawns += 1
	return entity


func _spawn_incoming() -> bool:
	if world == null or world.player == null or world.bullets == null:
		return false
	var player_pos := world.player.global_position
	var from := Vector2(
		minf(world.ctx.bounds.end.x - 32.0, player_pos.x + REFLECT_SPAWN_DISTANCE),
		clampf(player_pos.y, world.ctx.bounds.position.y + 32.0, world.ctx.bounds.end.y - 32.0))
	var aim := player_pos - from
	if aim.length_squared() < 1.0:
		return false
	if not world.bullets.spawn(ROUND, from, aim.normalized() * REFLECT_SPEED, BulletField.Team.ENEMY):
		return false
	incoming_shots += 1
	return true


func _prune() -> void:
	if world == null:
		_targets.clear()
		_homes.clear()
		return
	var kept_targets: Array[Entity] = []
	var kept_homes: Array[Vector2] = []
	for i in _targets.size():
		var entity := _targets[i]
		if entity == null or not is_instance_valid(entity) or entity.dead:
			continue
		if not world.ctx.enemies.has(entity):
			continue
		kept_targets.append(entity)
		kept_homes.append(_homes[i])
	_targets = kept_targets
	_homes = kept_homes
