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
## Optional volley fired once from the enemy's position when it dies.
@export var death_pattern: PatternDef
## Optional child enemy released on death (null = no death spawn).
@export var death_spawn: EnemyDef
## How many children a death releases (0 = no death spawn).
@export var death_spawn_count: int = 0
## Vertical fan between neighbouring death-spawn children, in pixels.
@export var death_spawn_spread: float = 24.0
@export var fire_interval: float = 1.6
@export var fire_delay: float = 0.6
@export var telegraph: float = 0.0
@export var drop: DropTable
## Child enemy id released by a Spawner; empty = no spawner.
@export var spawn_id: StringName
## Seconds between spawner releases (0 = Spawner default).
@export var spawn_interval: float = 0.0
## Live children allowed at once (0 = no cap).
@export var spawn_max: int = 0
@export var death_vfx: StringName = &"explode_small"
@export var hit_vfx: StringName = &"hit_spark"
## Total front arc in degrees that absorbs player shots (0 = no shield).
## Enemies face left, toward the player; shots from inside this arc never
## damage, they spark and vanish. Shots from behind or the flanks hit.
@export var front_shield_arc: float = 0.0
## Effect played where a front-shielded shot is absorbed.
@export var front_shield_spark: StringName = &"hit_spark"
## How white the sprite flashes on a hit (0..1).
@export_range(0.0, 1.0) var hit_flash: float = 1.0
## Behaviour id (charge, strafe, curve_dive, flock, regroup, sniper_orbit).
## Empty keeps MoveDef as the only motion.
@export var behavior_id: StringName = &""
## Tuning for `behavior_id`. Unknown keys are ignored.
@export var behavior_params: Dictionary = {}
## During a real run, the emitter fires this PatternGenerators volley
## instead of `patterns`. Fixtures that leave drive_behaviors off still
## fire `patterns`.
@export var generated_pattern: PatternDef
## Biggest size tier this enemy may roll: -1 auto (EnemySizeTable.cap_for),
## 0 never, 1 brute, 2 giant. Elites ignore it.
@export var size_cap: int = -1
@export var scene: PackedScene
