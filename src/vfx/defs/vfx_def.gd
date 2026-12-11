class_name VfxDef
extends Resource
## A complete effect: a list of blocks plus pooling rules. Lives in
## data/vfx/defs/<id>.tres. Gameplay refers to effects only by `id`.

@export var id: StringName
@export var blocks: Array[VfxBlockDef] = []
## One-shots release after this many seconds. Attached effects (beams,
## trails) linger this long after stop() so particles can finish.
@export var lifetime: float = 1.0
@export var pool_size: int = 8
## Hard cap on live instances; the oldest is stolen past this.
@export var max_alive: int = 24
## Higher survives the quality scaler longer.
@export var priority: int = 0
@export var tags: PackedStringArray = PackedStringArray()


func block_for_profile(i: int, compat: bool) -> VfxBlockDef:
	var b := blocks[i]
	if compat and b.compat_override != null:
		return b.compat_override
	return b
