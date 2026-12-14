class_name WorldContext
extends RefCounted
## What components may see of the world. GameWorld fills it each tick;
## tests build one directly. Components never reach for nodes by path.

var bullets: BulletField
var combat: CombatSpace
var rules: RuleSet = RuleSet.new()
var rng: SeededRng = SeededRng.new(1)
var rank := 0.0
var tick := 0
var time := 0.0
var dt := 1.0 / 60.0
var bounds := Rect2(0, 0, 1280, 720)
var scroll_speed := 90.0
var player_pos := Vector2(200, 360)
var player_alive := true
## GameWorld turns this on. Bare fixtures leave it off so MoveDef and the
## emitter interval stay exactly what the enemy tests authored.
var drive_behaviors := false
## DifficultyDirector outputs. 1 and 0 while the director is locked off.
var bullet_speed_scale := 1.0
var drop_bonus_scale := 0.0
## Player difficulty (DifficultyLevel.Id). 2 is NORMAL, the identity.
## The scales under it stay at 1 / 0 unless a run selects another level,
## so fixtures that never set them keep the authored timing.
var difficulty_id := 2
var enemy_fire_scale := 1.0
var damage_taken_scale := 1.0
var invuln_scale := 1.0
var telegraph_bias := 0.0
var telegraph_scale := 1.0
## OverkillHeat. 1 while the gun is at baseline, so a fresh ship fights the
## authored sector. GameWorld raises these only as firepower pulls ahead.
var enemy_hp_scale := 1.0
var spawn_heat := 1.0
var enemies: Array[Entity] = []
## Live pickups (Node2D) the player can collect; read by the autopilot.
var pickups: Array[Node2D] = []
## Rect2 danger zones (telegraphed and active boss beams).
var hazards: Array = []
## The level track being played, or null (tiled levels have no terrain).
var track: TrackRuntime
## Node that owns spawned projectiles (missiles) and pickups.
var spawn_root: Node2D
## damage_handler(hitbox: Hitbox, amount: float, at: Vector2) -> void
var damage_handler: Callable
## pickup_handler(pickup_id: StringName, at: Vector2) -> Node2D
var pickup_handler: Callable
## status_handler(entity: Entity, essence: StringName, damage: float) -> void
var status_handler: Callable
## devour_handler(eater: Entity, prey: Entity) -> void. GameWorld removes the
## prey without a kill; fixtures without it use the plain fallback below.
var devour_handler: Callable


func damage(hitbox: Hitbox, amount: float, at: Vector2) -> void:
	if damage_handler.is_valid():
		damage_handler.call(hitbox, amount, at)
	elif hitbox.health():
		hitbox.health().damage(amount)


func devour(eater: Entity, prey: Entity) -> void:
	if devour_handler.is_valid():
		devour_handler.call(eater, prey)
		return
	prey.dead = true
	enemies.erase(prey)
	prey.despawn()


func report_status(entity: Entity, essence: StringName, damage: float) -> void:
	if entity == null or not status_handler.is_valid():
		return
	status_handler.call(entity, essence, damage)


func spawn_pickup(pickup_id: StringName, at: Vector2) -> Node2D:
	if pickup_handler.is_valid():
		var spawned: Variant = pickup_handler.call(pickup_id, at)
		return spawned as Node2D
	return null


## (ceiling, floor) of the terrain at a screen x; far off screen when there
## is none.
func terrain_height_at(x: float) -> Vector2:
	return track.terrain_at(x) if track != null else TerrainStrip.NONE


func on_screen(p: Vector2, margin: float = 0.0) -> bool:
	return bounds.grow(margin).has_point(p)


## Live enemy hitboxes that can take damage, nearest first (ties by serial).
func targets_near(p: Vector2, radius: float) -> Array[Hitbox]:
	var out: Array[Hitbox] = []
	if combat == null:
		return out
	for hit in combat.overlap_circle(p, radius, CombatSpace.Layer.ENEMY_HURT, 64):
		var hb := instance_from_id(hit.collider_id) as Hitbox
		if hb and hb.is_damageable():
			out.append(hb)
	out.sort_custom(func(a: Hitbox, b: Hitbox) -> bool:
		var da := a.global_position.distance_squared_to(p)
		var db := b.global_position.distance_squared_to(p)
		if absf(da - db) > 0.01:
			return da < db
		return a.entity().serial < b.entity().serial)
	return out
