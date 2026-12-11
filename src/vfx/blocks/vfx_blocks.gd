class_name VfxBlocks
extends RefCounted
## Registry of building blocks by name. Adding a block = one script plus
## one line here; every VfxDef can then use it by name.

const SCRIPTS := {
	&"emitter": preload("res://src/vfx/blocks/emitter_block.gd"),
	&"glow_sprite": preload("res://src/vfx/blocks/glow_sprite_block.gd"),
	&"light_pop": preload("res://src/vfx/blocks/light_pop_block.gd"),
	&"ring": preload("res://src/vfx/blocks/ring_block.gd"),
	&"beam_core": preload("res://src/vfx/blocks/beam_core_block.gd"),
	&"lightning_arc": preload("res://src/vfx/blocks/lightning_arc_block.gd"),
	&"line_trail": preload("res://src/vfx/blocks/line_trail_block.gd"),
	&"distortion_event": preload("res://src/vfx/blocks/distortion_event_block.gd"),
	&"shake_event": preload("res://src/vfx/blocks/shake_event_block.gd"),
	&"hitstop_event": preload("res://src/vfx/blocks/hitstop_event_block.gd"),
	&"zoom_punch": preload("res://src/vfx/blocks/zoom_punch_block.gd"),
	&"post_pulse": preload("res://src/vfx/blocks/post_pulse_block.gd"),
	&"sound": preload("res://src/vfx/blocks/sound_block.gd"),
}


static func has(block: StringName) -> bool:
	return SCRIPTS.has(block)


static func create(block: StringName) -> VfxBlock:
	if not SCRIPTS.has(block):
		push_error("Unknown VFX block '%s'" % block)
		return null
	return SCRIPTS[block].new()


static func known_params(block: StringName) -> Array:
	if not SCRIPTS.has(block):
		return []
	return SCRIPTS[block].KNOWN_PARAMS


## Returns human-readable problems with a block def (empty = valid).
static func validate(b: VfxBlockDef) -> PackedStringArray:
	var errors := PackedStringArray()
	if not has(b.block):
		errors.append("unknown block '%s'" % b.block)
		return errors
	var known := known_params(b.block)
	for key in b.params:
		if not known.has(String(key)):
			errors.append("%s: unknown param '%s'" % [b.block, key])
	if b.block == &"hitstop_event" and b.delay != 0.0:
		errors.append("hitstop_event must have delay 0 (it freezes the simulation)")
	if b.compat_override != null:
		errors.append_array(validate(b.compat_override))
	return errors
