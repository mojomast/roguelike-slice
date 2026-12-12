class_name BulletPool
extends RefCounted
## Fixed-capacity struct-of-arrays bullets for one team. Slot i is also
## shape i of one shared PhysicsServer2D area in the CombatSpace, so hit
## queries return slot indices directly. Swap-remove keeps slots dense.

var team: int
var capacity: int
var count := 0
var pos := PackedVector2Array()
var vel := PackedVector2Array()
var age := PackedFloat32Array()
var def_index := PackedInt32Array()
## Weave phase in radians, fixed per bullet at spawn.
var phase := PackedFloat32Array()
var grazed := PackedByteArray()
## Instance id of the last target a piercing bullet hit (hit each target once).
var last_hit := PackedInt64Array()
## Edge reflections already spent by a player bullet (see RuleSet.shot_bounces).
var bounces := PackedInt32Array()

var area: RID
var _shape_of_slot: Array[RID] = []
var _combat: CombatSpace
var _dirty := false


func _init(p_team: int, p_capacity: int, combat: CombatSpace, layer: int, owner_id: int) -> void:
	team = p_team
	capacity = p_capacity
	_combat = combat
	for arr in [pos, vel]:
		arr.resize(capacity)
	age.resize(capacity)
	def_index.resize(capacity)
	phase.resize(capacity)
	grazed.resize(capacity)
	last_hit.resize(capacity)
	bounces.resize(capacity)
	_shape_of_slot.resize(capacity)
	area = combat.create_area(layer, owner_id)


## Slots get a shape lazily; disabled shapes stay in the area for reuse.
func ensure_shape(slot: int, shape: RID) -> void:
	var have := PhysicsServer2D.area_get_shape_count(area)
	while have <= slot:
		PhysicsServer2D.area_add_shape(area, shape, Transform2D.IDENTITY, true)
		_shape_of_slot[have] = shape
		have += 1
	if _shape_of_slot[slot] != shape:
		PhysicsServer2D.area_set_shape(area, slot, shape)
		_shape_of_slot[slot] = shape


func add(def_idx: int, shape: RID, p: Vector2, v: Vector2, wave_phase: float = 0.0) -> int:
	if count >= capacity:
		return -1
	var i := count
	count += 1
	pos[i] = p
	vel[i] = v
	age[i] = 0.0
	def_index[i] = def_idx
	phase[i] = wave_phase
	grazed[i] = 0
	last_hit[i] = 0
	bounces[i] = 0
	ensure_shape(i, shape)
	PhysicsServer2D.area_set_shape_transform(area, i, Transform2D(0.0, p))
	PhysicsServer2D.area_set_shape_disabled(area, i, false)
	_dirty = true
	return i


func remove(i: int) -> void:
	var last := count - 1
	if i != last:
		pos[i] = pos[last]
		vel[i] = vel[last]
		age[i] = age[last]
		def_index[i] = def_index[last]
		phase[i] = phase[last]
		grazed[i] = grazed[last]
		last_hit[i] = last_hit[last]
		bounces[i] = bounces[last]
		ensure_shape(i, _shape_of_slot[last])
		PhysicsServer2D.area_set_shape_transform(area, i, Transform2D(0.0, pos[i]))
	PhysicsServer2D.area_set_shape_disabled(area, last, true)
	count -= 1
	_dirty = true


func clear() -> void:
	for i in count:
		PhysicsServer2D.area_set_shape_disabled(area, i, true)
	count = 0
	_dirty = true


func write_transforms() -> void:
	for i in count:
		PhysicsServer2D.area_set_shape_transform(area, i, Transform2D(0.0, pos[i]))
	_dirty = true


## Shape edits are deferred by the server until the area itself moves;
## re-setting the area transform pushes them into the broadphase now.
func sync() -> void:
	if _dirty:
		PhysicsServer2D.area_set_transform(area, Transform2D.IDENTITY)
		_dirty = false


func dispose() -> void:
	_combat.free_area(area)
