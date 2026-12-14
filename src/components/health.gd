class_name Health
extends Node
## Hit points with optional invulnerability window. Emits damaged/died;
## whoever owns the entity decides what death means.

signal damaged(amount: float, remaining: float)
signal died

@export var max_hp: float = 1.0
var hp: float = 1.0
var invulnerable_time := 0.0
var is_dead := false


func _ready() -> void:
	hp = max_hp


func reset(new_max: float = -1.0) -> void:
	if new_max > 0.0:
		max_hp = new_max
	hp = max_hp
	is_dead = false
	invulnerable_time = 0.0


func fraction() -> float:
	return clampf(hp / max_hp, 0.0, 1.0) if max_hp > 0.0 else 0.0


func is_invulnerable() -> bool:
	return invulnerable_time > 0.0


## Restores hp up to max_hp. Returns the amount actually restored.
## Dead entities stay dead. Used by the weave's leech trigger.
func heal(amount: float) -> float:
	if is_dead or amount <= 0.0:
		return 0.0
	var before := hp
	hp = minf(max_hp, hp + amount)
	return hp - before


## Returns true if this hit killed it.
func damage(amount: float) -> bool:
	if is_dead or is_invulnerable() or amount <= 0.0:
		return false
	hp -= amount
	damaged.emit(amount, maxf(hp, 0.0))
	if hp <= 0.0:
		hp = 0.0
		is_dead = true
		died.emit()
		return true
	return false


func tick(dt: float, _world: WorldContext) -> void:
	if invulnerable_time > 0.0:
		invulnerable_time = maxf(0.0, invulnerable_time - dt)
