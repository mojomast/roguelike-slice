class_name BossPart
extends Entity
## A destructible boss part built by BossFactory. It owns its Health and its
## guns, and fires its own patterns while alive.
##
## The part's Hitbox lives as a direct child of the boss so the world's shot
## pass finds it; PartHitbox.entity() routes the damage back to this part
## instead of the boss hull. A destroyed part goes inert rather than freeing
## itself: the boss cached its child list at ready, so freeing a child there
## would leave a stale ticker.

signal destroyed(part: BossPart)


## A part hurtbox placed on the boss. It answers to its owning part so
## damage lands on the part's Health, never the boss Health pool.
class PartHitbox extends Hitbox:
	var part: Entity

	func entity() -> Entity:
		return part


var part_def: BossPartDef
var hitbox: Hitbox

var _health: Health
var _sprite: SkinnedSprite
var _guns: Array[Emitter] = []


## 0..1 health of this part (for the in-world bar).
func health_fraction() -> float:
	return _health.fraction() if _health != null else 0.0


func setup(part_def: BossPartDef, part_hitbox: Hitbox, body_scale: float = 1.0, muzzle_guard: float = 0.0) -> void:
	self.part_def = part_def
	entity_id = part_def.id
	team = Entity.Team.ENEMY
	position = part_def.offset * body_scale
	hitbox = part_hitbox
	var owned := part_hitbox as PartHitbox
	if owned:
		owned.part = self
	_sprite = BossSprite.new()
	_sprite.name = "Art"
	_sprite.asset_key = part_def.art_key
	_sprite.size = part_def.art_size
	_sprite.scale = Vector2.ONE * body_scale
	_sprite.flip_h = true
	add_child(_sprite)
	_health = Health.new()
	_health.name = "Health"
	_health.max_hp = part_def.hp
	_health.died.connect(_on_died)
	add_child(_health)
	if not part_def.patterns.is_empty():
		var gun := Emitter.new()
		gun.name = "Gun"
		gun.patterns = part_def.patterns
		gun.interval = part_def.fire_interval
		gun.initial_delay = part_def.fire_interval * 0.5
		gun.telegraph = part_def.telegraph
		gun.telegraph_vfx = &"telegraph"
		gun.muzzle_guard_radius = muzzle_guard
		add_child(gun)
		gun.telegraphed.connect(_flash)
		_guns.append(gun)


func health() -> Health:
	return _health


func tick(dt: float, world: WorldContext) -> void:
	if dead:
		return
	if _health:
		_health.tick(dt, world)
	for gun in _guns:
		if is_instance_valid(gun):
			gun.tick(dt, world)


func shots_fired() -> int:
	var total := 0
	for gun in _guns:
		if is_instance_valid(gun):
			total += gun.shots_fired
	return total


func guns_enabled(enabled: bool) -> void:
	for gun in _guns:
		if is_instance_valid(gun):
			gun.enabled = enabled


## Parts are never freed mid-run: the boss cached its ticker list at ready,
## and a freed child would leave a stale reference. Detach and go inert.
func despawn() -> void:
	if dead:
		return
	dead = true
	if hitbox and is_instance_valid(hitbox):
		hitbox.detach()
	removed.emit(self)


func _flash() -> void:
	if _sprite:
		_sprite.flash(0.12)


func _on_died() -> void:
	if dead:
		return
	dead = true
	if part_def and VFX.has_def(part_def.death_vfx):
		VFX.play(part_def.death_vfx, global_position)
	for gun in _guns:
		if is_instance_valid(gun):
			gun.enabled = false
			gun.queue_free()
	_guns.clear()
	if hitbox and is_instance_valid(hitbox):
		hitbox.set_radius(0.0)
		hitbox.detach()
	visible = false
	destroyed.emit(self)
