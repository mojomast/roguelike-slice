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
