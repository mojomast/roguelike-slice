class_name BossPartDef
extends Resource
## One destructible piece mounted on a boss. BossFactory turns each entry in
## BossDef.parts into a BossPart with its own Health, Hitbox and guns.

@export var id: StringName
## Offset from the hull centre (same space as BossDef.gun_offsets).
@export var offset: Vector2 = Vector2.ZERO
@export var hp: float = 60.0
## Radius of this part's circular hurtbox.
@export var hitbox_radius: float = 28.0
@export var patterns: Array[PatternDef] = []
## Armoured parts stop shots and never take damage (fixed plating).
@export var armored: bool = false
## The boss core stays armoured while a part with this flag is alive.
@export var exposes_core: bool = false
## Existing explode VFX id played when the part dies.
@export var death_vfx: StringName = &"explode_medium"
## Existing art key (docs/ASSET_CONTRACT.md); placeholders cover a miss.
@export var art_key: String = "enemy_spinner"
@export var art_size: Vector2 = Vector2(56, 56)
@export var fire_interval: float = 1.2
@export var telegraph: float = 0.0
