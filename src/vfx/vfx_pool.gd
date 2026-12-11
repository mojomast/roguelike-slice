class_name VfxPool
extends RefCounted
## Pool of VfxInstances for one VfxDef. Prewarm builds pool_size instances
## up front; when everything is busy it grows up to max_alive, then steals
## the oldest live instance.

var def: VfxDef
var profile: VfxProfile
var host: Node
var idle: Array[VfxInstance] = []
var alive: Array[VfxInstance] = []
var created := 0
var steals := 0
var _serial := 0


func _init(p_def: VfxDef, p_profile: VfxProfile, p_host: Node) -> void:
	def = p_def
	profile = p_profile
	host = p_host


func prewarm() -> void:
	while created < def.pool_size:
		idle.append(_create())


func acquire() -> VfxInstance:
	var inst: VfxInstance
	if not idle.is_empty():
		inst = idle.pop_back()
	elif created < maxi(def.max_alive, def.pool_size):
		inst = _create()
	else:
		inst = alive[0]
		inst.release()
		idle.erase(inst)
		steals += 1
	inst.generation = (inst.generation + 1) & 0xFFFF
	_serial += 1
	inst.serial = _serial
	alive.append(inst)
	return inst


func live_count() -> int:
	return alive.size()


func clear() -> void:
	for inst in alive.duplicate():
		inst.release()


func _create() -> VfxInstance:
	var inst := VfxInstance.new()
	host.add_child(inst)
	inst.setup(def, profile)
	inst.finished.connect(_on_finished)
	created += 1
	return inst


func _on_finished(inst: VfxInstance) -> void:
	alive.erase(inst)
	if not idle.has(inst):
		idle.append(inst)
