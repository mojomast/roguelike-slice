class_name DropOnDeath
extends Node
## Rolls a DropTable when the sibling Health dies and asks the world to
## spawn the pickup. Formation drops are handled by the stage instead.

@export var table: DropTable

## Extra chance after the table misses. Rolled on a child of the sector rng
## so the stream the soak seeds were tuned on does not move. The pickup is
## tagged abundant; the autopilot leaves it alone. Tables authored at 1.0
## stay on the original roll, and enemies with no table still drop nothing.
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
	var rules_bonus := _world.rules.f("capsule_drop_bonus") + _world.drop_bonus_scale
	var id := table.roll(_world.rng, rules_bonus)
	var abundant := false
	if id == &"":
		var entity := get_parent() as Entity
		var serial := entity.serial if entity != null else 0
		var side := _world.rng.child("abundant:%d" % serial)
		if side.chance(ABUNDANT_BONUS):
			id = table.roll(side, 1.0)
			abundant = id != &""
	if id == &"":
		return
	var node := _world.spawn_pickup(id, (get_parent() as Node2D).global_position)
	if abundant and node != null:
		node.set_meta("abundant", true)
