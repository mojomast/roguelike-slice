class_name VfxTintProfile
extends Resource
## Per-level look for the VFX library, layered on top of the renderer profile:
## a colour multiplier over every effect, how hot glowing things burn, and
## glow tuning. data/vfx/tints/<id>.tres, referenced by LevelDef.vfx_tint.

@export var id: StringName = &"neutral"
## Multiplies every effect's colour (VFX autoload modulate). Can exceed 1.
@export var tint: Color = Color.WHITE
## Scales VfxBus.overbright() (bullets, beams, sparks).
@export var overbright_mult: float = 1.0
@export var glow_intensity_mult: float = 1.0
@export var glow_strength_mult: float = 1.0
@export var glow_bloom_add: float = 0.0
