class_name BulletDef
extends Resource
## How one kind of bullet looks, moves and hurts. Lives in data/bullets/.

@export var id: StringName
## Collision radius in logical pixels. Kept smaller than the sprite on
## purpose: shmup players forgive near misses, never unfair hits.
@export var radius: float = 4.0
## Drawn size (length along travel, width).
@export var visual_size: Vector2 = Vector2(12, 12)
## Skin asset key; placeholder glow is used when the skin lacks it.
@export var sprite_key: String = "bullet_enemy_round"
@export var color: Color = Color(1.0, 0.3, 0.75)
## Procedural look (assets/vfx/materials/bullet_*.tres) used when the active
## skin has no sprite for sprite_key. Drawn on one MultiMesh per BulletDef.
@export var material: Material
@export var damage: float = 1.0
## Pierce bullets pass through targets, hitting each target once.
@export var pierce: bool = false
@export var lifetime: float = 6.0
## Speed change in px/s^2 along the travel direction (negative = brake).
@export var accel: float = 0.0
## Degrees per second the heading turns (curving streams).
@export var turn_rate: float = 0.0
## Minimum speed when braking with negative accel.
@export var min_speed: float = 40.0
@export var hit_vfx: StringName = &"hit_spark"
## Only enemy bullets can be grazed.
@export var grazeable: bool = true
## Sine-wave weave across the travel line: peak offset in px. 0 turns it off.
@export var wave_amplitude: float = 0.0
## Weave frequency in Hz.
@export var wave_frequency: float = 0.0
## Phase offset in radians for a shot's weave.
@export var wave_phase: float = 0.0
## Phase advanced per shot fired from this def, so paired shots can weave in
## opposite phase (pi).
@export var wave_phase_step: float = 0.0
## How parry, cancel and absorb effects treat this bullet (ProjectileClass.Kind).
@export var interaction: int = ProjectileClass.Kind.CANCELLABLE
