class_name VfxBlocks
extends RefCounted
## Registry of building blocks by name, discovered from this folder:
## `<name>_block.gd` registers block `<name>`. Adding a block is one new
## script (extending VfxBlock, declaring KNOWN_PARAMS); no shared file to
## edit, so parallel tickets never collide here.

const DIR := "res://src/vfx/blocks"
const SUFFIX := "_block.gd"
const BASE := "vfx_block.gd"

static var _scripts: Dictionary = {}


static func scripts() -> Dictionary:
	if _scripts.is_empty():
		var files := Array(ResourceLoader.list_directory(DIR))
		files.sort()
		for file: String in files:
			if file.ends_with(SUFFIX) and file != BASE:
				var script: Script = load(DIR.path_join(file))
				if script != null:
					_scripts[StringName(file.trim_suffix(SUFFIX))] = script
	return _scripts


static func names() -> Array[StringName]:
	var out: Array[StringName] = []
	for key: StringName in scripts():
		out.append(key)
	return out


static func has(block: StringName) -> bool:
	return scripts().has(block)


static func create(block: StringName) -> VfxBlock:
	if not has(block):
		push_error("Unknown VFX block '%s'" % block)
		return null
	var script: Script = scripts()[block]
	return script.new()


static func known_params(block: StringName) -> Array:
	if not has(block):
		return []
	var script: Script = scripts()[block]
	var consts := script.get_script_constant_map()
	return consts.get("KNOWN_PARAMS", [])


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
