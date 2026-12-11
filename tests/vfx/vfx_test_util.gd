extends RefCounted
## Helpers shared by the VFX tests: drive instances without waiting frames.


static func tick_all(bus: Node, seconds: float, dt: float = 1.0 / 60.0) -> void:
	for i in int(ceil(seconds / dt)):
		for c in bus.get_children():
			if c is VfxInstance and (c as VfxInstance).active:
				(c as VfxInstance).tick(dt)


static func block_kinds(def: VfxDef) -> Array[StringName]:
	var out: Array[StringName] = []
	for b in def.blocks:
		out.append(b.block)
	return out
