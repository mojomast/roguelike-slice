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
	_opts = opts
	_elapsed = 0.0
	_since_stop = 0.0
	_stopped = false
	_target = target
	_attached = target != null
	global_position = target.global_position if target else at
	rotation = float(opts.get("rotation", 0.0))
	z_index = int(opts.get("z_index", 30))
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
