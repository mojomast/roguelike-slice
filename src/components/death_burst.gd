class_name DeathBurst
extends Node
## Fires one PatternDef volley from the sibling Health's death. EnemyFactory
## adds this component only when EnemyDef.death_pattern is set, so enemies
## without one keep exactly the components they had before. The volley goes
## through PatternRunner just like an Emitter volley, so there is no second
## copy of the bullet-spawning logic.

signal fired(pattern: PatternDef)

@export var pattern: PatternDef
@export var team: int = BulletField.Team.ENEMY

## True once the death volley has fired; it never repeats.
var done := false

var _world: WorldContext


func tick(_dt: float, world: WorldContext) -> void:
	_world = world


func _ready() -> void:
	var health := (get_parent() as Entity).health() if get_parent() is Entity else null
	if health:
		health.died.connect(_on_died)


func _on_died() -> void:
	if done or pattern == null:
		return
	done = true
	if _world == null or _world.bullets == null:
		return
	var body := get_parent() as Node2D
	var origin := body.global_position if body else Vector2.ZERO
	PatternRunner.fire(pattern, _world.bullets, team, origin, _world.player_pos, 0.0,
		_world.rank, _world.rules.f("bullet_speed_mult"), _world.rng)
	fired.emit(pattern)
