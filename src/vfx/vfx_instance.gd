class_name VfxInstance
extends Node2D
## Runtime container for one pooled effect. Builds its blocks once, then is
## replayed many times. Zero-delay blocks start synchronously inside play()
## (so hit-stop requests land in the same simulation tick); delayed blocks
## start in real time.
##
## Lifetime: a one-shot releases when every block has finished or after
## def.lifetime seconds, whichever comes first. An attached effect follows
## its target until stop() (or the target leaves the tree), then gets the
## same rule counted from the stop.

signal finished(instance: VfxInstance)

const COLOR_ROLE_META := &"color_role"
const COLOR_ROLE_OPT := "color_role"
const COLOR_OPT := "color"
const ROLE_TAG_PREFIX := "color_role:"

var def: VfxDef
var generation := 0
var active := false
var serial := 0
var blocks: Array[VfxBlock] = []
var _delays := PackedFloat32Array()
var _started := PackedByteArray()
var _opts: Dictionary = {}
var _elapsed := 0.0
var _target: Node2D
var _attached := false
var _stopped := false
var _since_stop := 0.0


static func color_role_for(p_def: VfxDef, opts: Dictionary = {}) -> StringName:
	var raw: Variant = null
	if opts.has(COLOR_ROLE_OPT):
		raw = opts[COLOR_ROLE_OPT]
	elif opts.has(COLOR_ROLE_META):
		raw = opts[COLOR_ROLE_META]
	elif p_def != null and p_def.has_meta(COLOR_ROLE_META):
		raw = p_def.get_meta(COLOR_ROLE_META)
	if raw is StringName:
		var sn: StringName = raw as StringName
		if sn != &"":
			return sn
	elif raw is String:
		var s: String = raw as String
		if not s.is_empty():
			return StringName(s)
	if p_def != null:
		for tag: String in p_def.tags:
			if tag.begins_with(ROLE_TAG_PREFIX):
				var suffix := tag.trim_prefix(ROLE_TAG_PREFIX)
				if not suffix.is_empty():
					return StringName(suffix)
	return &""


static func resolve_opts(p_def: VfxDef, opts: Dictionary) -> Dictionary:
	var role := color_role_for(p_def, opts)
	if role == &"":
		return opts
	var has_color := opts.has(COLOR_OPT)
	var base := VfxBlock.color_param(opts.get(COLOR_OPT, Color.WHITE), Color.WHITE)
	var resolved := VfxTintProfile.resolve_color_for(VfxBus.tint, role, base)
	if resolved == base and not has_color:
		return opts
	var out := opts.duplicate()
	out[COLOR_OPT] = resolved
	return out


func setup(p_def: VfxDef, profile: VfxProfile) -> void:
	def = p_def
	name = "Vfx_%s" % def.id
	visible = false
	set_process(false)
	for i in def.blocks.size():
		var bdef := def.block_for_profile(i, profile.compat)
		var block := VfxBlocks.create(bdef.block)
		if block == null:
			continue
		add_child(block)
		block.setup(bdef, profile)
		blocks.append(block)
		_delays.append(bdef.delay)
	_started.resize(blocks.size())


func play(at: Vector2, opts: Dictionary, target: Node2D = null) -> void:
	active = true
	visible = true
	_opts = resolve_opts(def, opts)
	_elapsed = 0.0
	_since_stop = 0.0
	_stopped = false
	_target = target
	_attached = target != null
	global_position = target.global_position if target else at
	rotation = float(_opts.get("rotation", 0.0))
	z_index = int(_opts.get("z_index", 30))
	_started.fill(0)
	set_process(true)
	for i in blocks.size():
		if _delays[i] <= 0.0:
			_started[i] = 1
			blocks[i].start(_opts)


func stop(immediate: bool = false) -> void:
	if not active:
		return
	if immediate:
		release()
	elif not _stopped:
		_stopped = true
		for b in blocks:
			b.stop()


func set_param(key: StringName, value: Variant) -> void:
	if key == &"rotation":
		rotation = float(value)
		return
	if key == &"position":
		global_position = value
		return
	for b in blocks:
		b.set_param(key, value)


func release() -> void:
	if not active:
		return
	active = false
	visible = false
	_target = null
	set_process(false)
	for b in blocks:
		b.reset()
	finished.emit(self)


func _process(delta: float) -> void:
	tick(delta)


func tick(delta: float) -> void:
	if not active:
		return
	_elapsed += delta
	if _stopped or not _attached:
		_since_stop += delta
	if _attached and not _stopped:
		if is_instance_valid(_target) and _target.is_inside_tree():
			global_position = _target.global_position
		else:
			stop()
	for i in blocks.size():
		if _started[i] == 0 and _elapsed >= _delays[i]:
			_started[i] = 1
			blocks[i].start(_opts)
		blocks[i].tick(delta)
	if (not _attached or _stopped) and (_all_finished() or _since_stop >= def.lifetime):
		release()


func _all_finished() -> bool:
	for i in blocks.size():
		if _started[i] == 0 or not blocks[i].is_finished():
			return false
	return true
