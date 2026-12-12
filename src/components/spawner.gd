class_name Spawner
extends Node
## Releases child enemies by id on a cadence. The factory adds one only when
## EnemyDef.spawn_id is set. Children go through the host world's spawn path
## when it exposes one, so they are registered like any other enemy; tests and
## custom hosts may provide `spawn_handler` instead.

signal spawned(enemy: Entity)

const ENEMY_DIR := "res://data/enemies"
const MIN_INTERVAL := 0.05
const DEFAULT_INTERVAL := 2.0
const TIMER_EPSILON := 0.000001
const MIN_COUNT := 1
const DEFAULT_COUNT := 1
const SPAWN_OFFSET := Vector2(-40, 0)
const VERTICAL_SPREAD := 32.0

@export var enemy_id: StringName
## How many children each trigger releases.
@export var count: int = DEFAULT_COUNT
@export var interval: float = DEFAULT_INTERVAL:
	set(value):
		interval = maxf(value, MIN_INTERVAL)
		_timer = interval
## Live children allowed at once; 0 means no cap.
@export var max_alive: int = 0
@export var spawn_offset: Vector2 = SPAWN_OFFSET
@export var vertical_spread: float = VERTICAL_SPREAD

## Optional override: handler(def: EnemyDef, at: Vector2, mirror: bool) -> Entity.
var spawn_handler: Callable

var _timer := 0.0
var _spawned: Array[Entity] = []
var _enabled := true
var _def: EnemyDef

static var _catalog: Dictionary = {}


func _ready() -> void:
	_timer = interval
	var owner_entity := get_parent() as Entity
	if owner_entity:
		var health := owner_entity.health()
		if health:
			health.died.connect(_on_owner_died)


## Factory entry point: wires the three EnemyDef spawn fields.
func configure(p_enemy_id: StringName, p_interval: float, p_max_alive: int,
		p_count: int = DEFAULT_COUNT) -> void:
	enemy_id = p_enemy_id
	interval = p_interval if p_interval > 0.0 else DEFAULT_INTERVAL
	interval = maxf(interval, MIN_INTERVAL)
	max_alive = p_max_alive
	count = maxi(p_count, MIN_COUNT)
	_def = _load_def(enemy_id)
	_timer = interval


func tick(dt: float, world: WorldContext) -> void:
	if not _enabled or enemy_id == &"" or _owner_dead():
		return
	_prune()
	_timer -= dt
	while _timer <= TIMER_EPSILON:
		_timer += interval
		if _at_capacity():
			break
		_release(world)


func alive_count() -> int:
	_prune()
	return _spawned.size()


func release(world: WorldContext) -> void:
	if _enabled and not _owner_dead() and not _at_capacity():
		_release(world)


func _release(world: WorldContext) -> void:
	var def := _def
	if def == null:
		def = _load_def(enemy_id)
		_def = def
	if def == null:
		return
	for i in count:
		if _at_capacity():
			break
		var child := _spawn_child(def, world, i)
		if child:
			_spawned.append(child)
			spawned.emit(child)


func _spawn_child(def: EnemyDef, world: WorldContext, slot: int) -> Entity:
	var body := get_parent() as Node2D
	var at := spawn_offset
	if body:
		at += body.global_position
	if count > 1:
		at.y += (float(slot) - float(count - 1) * 0.5) * vertical_spread
	if spawn_handler.is_valid():
		return spawn_handler.call(def, at, false) as Entity
	var host := _spawn_host(world)
	if host and host.has_method(&"_spawn_enemy"):
		var before := world.enemies.size()
		host.call(&"_spawn_enemy", def, at, false, -1, false)
		if world.enemies.size() > before:
			return world.enemies.back()
	return _spawn_in_world(def, at, world)


## GameWorld owns the spawn handler and exposes it through the node that holds
## WorldContext.spawn_root. WorldContext has no enemy spawn callable of its own.
func _spawn_host(world: WorldContext) -> Node:
	if world.spawn_root == null:
		return null
	return world.spawn_root.get_parent()


func _spawn_in_world(def: EnemyDef, at: Vector2, world: WorldContext) -> Entity:
	if world.spawn_root == null:
		return null
	var child := EnemyFactory.build(def, at)
	world.spawn_root.add_child(child)
	if world.combat:
		for hb in child.get_components(Hitbox):
			(hb as Hitbox).attach(world.combat)
	world.enemies.append(child)
	return child


func _at_capacity() -> bool:
	return max_alive > 0 and _spawned.size() >= max_alive


func _owner_dead() -> bool:
	var owner_entity := get_parent() as Entity
	return owner_entity != null and owner_entity.dead


func _prune() -> void:
	var live: Array[Entity] = []
	for child in _spawned:
		if is_instance_valid(child) and not child.dead and not child.is_queued_for_deletion():
			live.append(child)
	_spawned = live


func _on_owner_died() -> void:
	_enabled = false


static func _load_def(id: StringName) -> EnemyDef:
	if _catalog.is_empty():
		_catalog = ResourceDirectory.index_by_id(ENEMY_DIR)
	return _catalog.get(id) as EnemyDef
