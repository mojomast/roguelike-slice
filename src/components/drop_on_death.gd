class_name DropOnDeath
extends Node
## Rolls a DropTable when the sibling Health dies and asks the world to
## spawn the pickup. Formation drops are handled by the stage instead.

@export var table: DropTable

## Added to every existing table's roll. Tables authored at 1.0 stay certain
## (the roll clamps), and enemies with no table still drop nothing.
const ABUNDANT_BONUS := 0.55

var _world: WorldContext


func tick(_dt: float, world: WorldContext) -> void:
	_world = world


func _ready() -> void:
	var health := (get_parent() as Entity).health() if get_parent() is Entity else null
	if health:
		health.died.connect(_on_died)


func _on_died() -> void:
	if table == null or _world == null:
		return
	var bonus := _world.rules.f("capsule_drop_bonus") + _world.drop_bonus_scale + ABUNDANT_BONUS
	var id := table.roll(_world.rng, bonus)
	if id != &"":
		_world.spawn_pickup(id, (get_parent() as Node2D).global_position)
