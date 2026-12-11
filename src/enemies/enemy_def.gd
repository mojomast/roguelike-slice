class_name EnemyDef
extends Resource
## One enemy type. data/enemies/<id>.tres. EnemyFactory composes an Entity
## from components using these values; set `scene` to use a hand-built
## scene instead (it must have an Entity root with the usual components).

@export var id: StringName
@export var display_name: String
@export var sprite_key: String = "enemy_dart"
## Logical size used by placeholder art.
@export var size: Vector2 = Vector2(40, 28)
@export var tint: Color = Color.WHITE
## Art faces right; enemies fly left, so they are mirrored by default.
@export var flip: bool = true
@export var hp: float = 1.0
@export var hitbox_radius: float = 14.0
@export var points: int = 100
@export var move: MoveDef
@export var patterns: Array[PatternDef] = []
@export var fire_interval: float = 1.6
@export var fire_delay: float = 0.6
@export var telegraph: float = 0.0
@export var drop: DropTable
@export var death_vfx: StringName = &"explode_small"
@export var hit_vfx: StringName = &"hit_spark"
## How white the sprite flashes on a hit (0..1).
@export_range(0.0, 1.0) var hit_flash: float = 1.0
@export var scene: PackedScene
