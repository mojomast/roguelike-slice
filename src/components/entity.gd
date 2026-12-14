class_name Entity
extends Node2D
## Generic composition root for anything that lives in the playfield. It
## has no behaviour of its own: child components with a
## `tick(dt, world: WorldContext)` method run in child order each fixed step.

signal removed(entity: Entity)

enum Team { PLAYER = 0, ENEMY = 1 }

@export var entity_id: StringName
@export var team: Team = Team.ENEMY
@export var points: int = 0
## The data resource this entity was built from (EnemyDef, BossDef...).
var def: Resource
## Monotonic spawn number from GameWorld; used for deterministic ordering.
var serial := 0
## Enemies spawned by the same wave share a formation id (-1 = none).
var formation_id := -1
var dead := false
## Enemy-time multiplier: scales the dt every component sees, so movement
## and fire cadence slow or quicken together. Sized enemies set it.
var tempo := 1.0
var _tickers: Array[Node] = []


func _ready() -> void:
	refresh_components()


func refresh_components() -> void:
	_tickers.clear()
	for c in get_children():
		if c.has_method("tick"):
			_tickers.append(c)


func tick(dt: float, world: WorldContext) -> void:
	var step := dt * tempo
	for c in _tickers:
		if dead:
			return
		c.tick(step, world)


func get_component(type: Script) -> Node:
	for c in get_children():
		if is_instance_of(c, type):
			return c
	return null


func get_components(type: Script) -> Array[Node]:
	var out: Array[Node] = []
	for c in get_children():
		if is_instance_of(c, type):
			out.append(c)
	return out


func health() -> Health:
	return get_component(Health) as Health


## Removes the entity from play and frees it at the end of the frame.
func despawn() -> void:
	if dead and not is_inside_tree():
		return
	dead = true
	for hb in get_components(Hitbox):
		(hb as Hitbox).detach()
	removed.emit(self)
	queue_free()
