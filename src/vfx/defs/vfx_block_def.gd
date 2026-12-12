class_name VfxBlockDef
extends Resource
## One building block inside a VfxDef: which block, when it starts and its
## parameters. The block validates its own params (VfxBlock.KNOWN_PARAMS).

@export var block: StringName
## Seconds after play() before this block starts. Gameplay-affecting blocks
## (hitstop_event) must use 0 so the simulation stays deterministic.
@export var delay: float = 0.0
@export var params: Dictionary = {}
## Optional look, e.g. a ShaderMaterial from assets/vfx/materials/.
@export var material: Material
@export var texture: Texture2D
## Used instead of this block when the renderer profile is Compatibility.
@export var compat_override: VfxBlockDef
## Art key that replaces this block: when the active art set has it (e.g. a
## flipbook strip in the same effect), this procedural block is skipped.
@export var skip_if_art: String = ""
