class_name BossDef
extends Resource
## A boss: armored hull + weak-point core, phases by HP. data/bosses/.

@export var id: StringName
@export var display_name: String
@export var sprite_key: String = "boss_core_warden"
@export var core_sprite_key: String = "boss_core_warden_core"
@export var size: Vector2 = Vector2(256, 192)
@export var hp: float = 260.0
@export var points: int = 20000
@export var core_offset: Vector2 = Vector2(-40, 0)
@export var core_radius: float = 22.0
@export var core_damage_mult: float = 1.0
## Armored hull circles (offset.x, offset.y, radius) that block shots.
@export var hull_circles: Array[Vector3] = []
@export var enter_from: Vector2 = Vector2(1500, 360)
@export var phases: Array[BossPhaseDef] = []
## Bullet emitters mounted on the hull (offsets from centre).
@export var gun_offsets: Array[Vector2] = [Vector2(-60, 0)]
## Destructible parts mounted on the hull. Empty for a one-piece boss.
@export var parts: Array[BossPartDef] = []
@export var phase_vfx: StringName = &"boss_phase"
@export var death_vfx: StringName = &"explode_boss"
@export var hit_vfx: StringName = &"hit_spark"
## How white the hull flashes on a hit (0..1). Bosses are hit many times a
## second, so a full white-out would keep the whole hull blown out.
@export_range(0.0, 1.0) var hit_flash: float = 0.3

## Uniform size multiplier for the whole body: art, hull circles, core, guns
## and parts. The authored geometry above stays at 1x; the helpers below return
## what actually spawns. 1.0 keeps a def exactly as authored.
@export_range(0.5, 4.0) var body_scale: float = 1.0
## Leftmost world x the boss's hitboxes may reach while moving (0 = no clamp).
## Keeps a lane on the player's side of the screen free of hull.
@export var arena_front_x: float = 0.0
## A gun holds fire while the player is inside this radius of its muzzle, so a
## scaled-forward gun cannot spawn bullets on top of the player (0 = off).
@export var muzzle_safe_radius: float = 0.0


func scaled_size() -> Vector2:
	return size * body_scale


func scaled_core_offset() -> Vector2:
	return core_offset * body_scale


func scaled_core_radius() -> float:
	return core_radius * body_scale


func scaled_hull_circle(i: int) -> Vector3:
	return hull_circles[i] * body_scale


func scaled_gun_offset(i: int) -> Vector2:
	return gun_offsets[i] * body_scale


## Smallest x offset (from the boss centre) reached by any hitbox: hull
## circles, the core and every part. Used by the arena clamp.
func front_extent() -> float:
	var front := core_offset.x - core_radius
	for c in hull_circles:
		front = minf(front, c.x - c.z)
	for part in parts:
		front = minf(front, part.offset.x - part.hitbox_radius)
	return front * body_scale
