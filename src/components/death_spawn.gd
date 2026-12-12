class_name DeathSpawn
extends Node
## Spawns child enemies from the sibling Health's death. EnemyFactory adds
## this component only when EnemyDef.death_spawn is set and
## death_spawn_count > 0, so enemies without one keep their old components.
## Children fan out vertically by spread and go through the same world path
## the Spawner component uses, so they register like any other enemy. A child
## built from the owner's own EnemyDef has its DeathSpawn stripped, which
## stops the split from recursing.

signal spawned(enemy: Entity)

@export var child_def: EnemyDef
## How many children one death releases.
@export var count: int = 0
## Vertical distance between neighbouring children, in pixels.
@export var spread: float = 24.0

## Optional override: handler(def: EnemyDef, at: Vector2, mirror: bool) -> Entity.
var spawn_handler: Callable

## True once the children have been released; it never repeats.
var done := false

var _world: WorldContext


func tick(_dt: float, world: WorldContext) -> void:
	_world = world


func _ready() -> void:
	var health := (get_parent() as Entity).health() if get_parent() is Entity else null
	if health:
		health.died.connect(_on_died)


func _on_died() -> void:
	if done or child_def == null or count <= 0:
		return
	done = true
	var body := get_parent() as Node2D
	var origin := body.global_position if body else Vector2.ZERO
	for slot in count:
		_spawn_child(origin, slot)


func _spawn_child(origin: Vector2, slot: int) -> Entity:
	var at := origin
	if count > 1:
		at.y += (float(slot) - float(count - 1) * 0.5) * spread
	var child := _build_child(at)
	if child == null:
		return null
	_strip_recursion(child)
	spawned.emit(child)
	return child


func _build_child(at: Vector2) -> Entity:
	if spawn_handler.is_valid():
		return spawn_handler.call(child_def, at, false) as Entity
	return _spawn_in_world(at)


## GameWorld owns the spawn handler and exposes it through the node that holds
## WorldContext.spawn_root. WorldContext has no enemy spawn callable of its own.
func _spawn_host(world: WorldContext) -> Node:
	if world.spawn_root == null:
		return null
	return world.spawn_root.get_parent()


func _spawn_in_world(at: Vector2) -> Entity:
	var world := _world
	if world == null:
		return null
	var host := _spawn_host(world)
	if host and host.has_method(&"_spawn_enemy"):
		var before := world.enemies.size()
		host.call(&"_spawn_enemy", child_def, at, false, -1, false)
		if world.enemies.size() > before:
			return world.enemies.back()
	if world.spawn_root == null:
		return null
	var child := EnemyFactory.build(child_def, at)
	world.spawn_root.add_child(child)
	if world.combat:
		for hb in child.get_components(Hitbox):
			(hb as Hitbox).attach(world.combat)
	world.enemies.append(child)
	return child


func _strip_recursion(child: Entity) -> void:
	var owner := get_parent() as Entity
	if owner == null or child.def != owner.def:
		return
	var nested := child.get_component(DeathSpawn) as DeathSpawn
	if nested == null:
		return
	child.remove_child(nested)
	nested.queue_free()
	child.refresh_components()
