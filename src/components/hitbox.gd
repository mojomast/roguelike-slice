class_name Hitbox
extends Node2D
## A circular hurtbox registered as a PhysicsServer2D area in the
## CombatSpace (no Area2D node). Bullets, beams, rails, lightning and
## missiles find it through CombatSpace queries. Armored hitboxes stop
## shots without taking damage (boss hull); damage_mult rewards weak points.

@export var radius: float = 12.0
@export var team: Entity.Team = Entity.Team.ENEMY
@export var armored: bool = false
@export var damage_mult: float = 1.0
## Touching the player with this hitbox hurts the player.
@export var contact_damage: bool = true

var area: RID
var _combat: CombatSpace
var _shape: RID


func attach(combat: CombatSpace) -> void:
	detach()
	_combat = combat
	var layer := CombatSpace.Layer.PLAYER_HURT if team == Entity.Team.PLAYER else CombatSpace.Layer.ENEMY_HURT
	area = combat.create_area(layer, get_instance_id())
	_shape = PhysicsServer2D.circle_shape_create()
	PhysicsServer2D.shape_set_data(_shape, radius)
	PhysicsServer2D.area_add_shape(area, _shape)
	sync()


func detach() -> void:
	if _combat and area.is_valid():
		_combat.free_area(area)
		PhysicsServer2D.free_rid(_shape)
	area = RID()
	# free_rid does not clear the handle. Continue can resize before respawn.
	_shape = RID()
	_combat = null


func is_attached() -> bool:
	return area.is_valid()


func set_radius(r: float) -> void:
	radius = r
	if _shape.is_valid():
		PhysicsServer2D.shape_set_data(_shape, r)
		sync()


## Moving the area (not its shape) updates the broadphase immediately.
func sync() -> void:
	if area.is_valid():
		PhysicsServer2D.area_set_transform(area, Transform2D(0.0, global_position))


func tick(_dt: float, _world: WorldContext) -> void:
	sync()


func entity() -> Entity:
	var n := get_parent()
	while n != null and not n is Entity:
		n = n.get_parent()
	return n as Entity


func health() -> Health:
	var e := entity()
	return e.health() if e else null


func is_damageable() -> bool:
	var e := entity()
	return e != null and not e.dead and not armored


func _exit_tree() -> void:
	detach()
