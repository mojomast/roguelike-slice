class_name VfxBus
extends Node2D
## Autoload "VFX": the single pooled spawner. Gameplay plays effects by id
## and gets an int handle back, never a node:
##   VFX.play(&"explode_small", pos, {rotation = r, intensity = 1.0})
##   var h := VFX.attach(&"missile_trail", missile_node)
##   VFX.set_param(h, &"length", 640.0)   VFX.stop(h)
## Any system can also emit EventBus.vfx_requested(id, pos, rotation).
## Handles are generation-tagged, so a stale handle is a harmless no-op.

const DEFS_DIR := "res://data/vfx/defs"

static var profile: VfxProfile
## The active level's tint (LevelDef.vfx_tint); null = neutral.
static var tint: VfxTintProfile

var _defs: Dictionary = {}
var _pools: Dictionary = {}
var _by_slot: Array[VfxInstance] = []
var _slot_of: Dictionary = {}
var _unknown_warned: Dictionary = {}
var weave: WeaveFx


static func overbright() -> float:
	var base := profile.overbright if profile else 1.8
	return base * (tint.overbright_mult if tint else 1.0)


func _ready() -> void:
	z_index = 30
	if profile == null:
		profile = VfxProfile.for_method(VfxProfile.current_method())
	_defs = ResourceDirectory.index_by_id(DEFS_DIR)
	EventBus.vfx_requested.connect(func(id: StringName, pos: Vector2, rot: float) -> void:
		play(id, pos, {"rotation": rot}))
	EventBus.level_changed.connect(func(_id: StringName, _n: String) -> void: use_tint(tint))
	use_tint(tint)
	if name == &"VFX":
		weave = WeaveFx.new()
		add_child(weave)


## Every pooled instance is a child of this node, so one modulate tints all.
func use_tint(t: VfxTintProfile) -> void:
	tint = t
	modulate = t.tint if t else Color.WHITE


func use_profile(p: VfxProfile) -> void:
	clear_all()
	for pool: VfxPool in _pools.values():
		for inst in pool.idle:
			inst.queue_free()
	_pools.clear()
	_by_slot.clear()
	_slot_of.clear()
	profile = p


func has_def(id: StringName) -> bool:
	return _defs.has(id)


func get_def(id: StringName) -> VfxDef:
	return _defs.get(id)


func def_ids() -> Array:
	var ids := _defs.keys()
	ids.sort()
	return ids


func register_def(def: VfxDef) -> void:
	_defs[def.id] = def


func play(id: StringName, at: Vector2, opts: Dictionary = {}) -> int:
	var inst := _acquire(id)
	if inst == null:
		return 0
	inst.play(at, opts)
	if weave:
		weave.style(inst, id, at, opts)
	return _handle(inst)


func attach(id: StringName, to: Node2D, opts: Dictionary = {}) -> int:
	var inst := _acquire(id)
	if inst == null:
		return 0
	inst.play(to.global_position, opts, to)
	return _handle(inst)


func set_param(handle: int, key: StringName, value: Variant) -> void:
	var inst := _resolve(handle)
	if inst:
		inst.set_param(key, value)


func stop(handle: int, immediate: bool = false) -> void:
	var inst := _resolve(handle)
	if inst:
		inst.stop(immediate)


func is_alive(handle: int) -> bool:
	return _resolve(handle) != null


func shake(trauma: float) -> void:
	EventBus.shake_requested.emit(trauma)


func hitstop(ticks: int) -> void:
	EventBus.hitstop_requested.emit(ticks)


func zoom_punch(amount: float) -> void:
	EventBus.zoom_punch_requested.emit(amount)


func prewarm(ids: Array = []) -> void:
	for id in (ids if not ids.is_empty() else _defs.keys()):
		var pool := _pool(id)
		if pool:
			pool.prewarm()


func clear_all() -> void:
	if weave:
		weave.reset()
	for pool: VfxPool in _pools.values():
		pool.clear()


func stats() -> Dictionary:
	var alive := {}
	var created := 0
	var steals := 0
	var total_alive := 0
	for id in _pools:
		var pool: VfxPool = _pools[id]
		alive[id] = pool.live_count()
		total_alive += pool.live_count()
		created += pool.created
		steals += pool.steals
	return {"alive": alive, "total_alive": total_alive, "created": created, "steals": steals,
		"profile": profile.id if profile else &""}


func _pool(id: StringName) -> VfxPool:
	if _pools.has(id):
		return _pools[id]
	var def: VfxDef = _defs.get(id)
	if def == null:
		if not _unknown_warned.has(id):
			_unknown_warned[id] = true
			push_warning("Unknown VFX id '%s'" % id)
		return null
	var pool := VfxPool.new(def, profile, self)
	_pools[id] = pool
	return pool


func _acquire(id: StringName) -> VfxInstance:
	var pool := _pool(id)
	if pool == null:
		return null
	var inst := pool.acquire()
	if not _slot_of.has(inst):
		_slot_of[inst] = _by_slot.size()
		_by_slot.append(inst)
	return inst


func _handle(inst: VfxInstance) -> int:
	return (int(_slot_of[inst]) + 1) * 65536 + inst.generation


func _resolve(handle: int) -> VfxInstance:
	if handle <= 0:
		return null
	var slot := handle / 65536 - 1
	if slot < 0 or slot >= _by_slot.size():
		return null
	var inst := _by_slot[slot]
	if not is_instance_valid(inst) or not inst.active or inst.generation != (handle & 0xFFFF):
		return null
	return inst
