class_name RailWeaponPool
extends RefCounted
## Recycled dictionaries are also the renderer's read-only rail primitives.

var live: Array[Dictionary] = []
var idle: Array[Dictionary] = []
var capacity: int
## Optional attributed archetype cause, retired once when its slot leaves the pool.
var cause_retired: Callable = Callable()
var launch_source: Callable = Callable()
var _next_serial := 0


func _init(limit: int) -> void:
	capacity = limit
	for _i in limit:
		idle.append({"hit": {}, "elements": [], "triggers": [], "points": PackedVector3Array()})


func acquire(kind: StringName, at: Vector3) -> Dictionary:
	if idle.is_empty():
		return {}
	var p: Dictionary = idle.pop_back()
	_next_serial += 1
	p.serial = _next_serial
	p.hit.clear()
	p.elements.clear()
	p.triggers.clear()
	p.points = PackedVector3Array()
	p.kind = kind
	p.position = at
	p.previous = at
	p.origin = at
	p.from = at
	p.to = at
	p.velocity = Vector3.ZERO
	p.direction = Vector3.BACK
	p.side = Vector3.RIGHT
	p.up = Vector3.UP
	p.color = Color.WHITE
	p.asset_key = ""
	p.vfx_id = &""
	p.impact_vfx = &""
	p.look = {}
	p.effect = {}
	p.trail = {}
	p.weapon_id = &""
	p.essence = &""
	p.bullet = null
	p.weapon = null
	p.stack = null
	p.cause = {}
	p.launch = launch_source.call() if launch_source.is_valid() else {}
	p.composition = {}
	p.age = 0.0
	p.life = 1.0
	p.delay = 0.0
	p.damage = 0.0
	p.radius = 0.1
	p.start_radius = 0.1
	p.width = 0.1
	p.size = Vector2(0.3, 0.1)
	p.speed = 0.0
	p.travel = 0.0
	p.growth = 0.0
	p.max_radius = 0.0
	p.phase = 0.0
	p.pierce = 0
	p.bounces = 0
	p.homing = 0.0
	p.split = 0
	p.chain = 0
	p.helix = 0.0
	p.orbit = 0.0
	p.orbit_arm = 0.0
	p.returning = false
	p.phase_skip = false
	p.phased = false
	p.mine = false
	p.fragment = false
	p.depth = 0
	p.element_scale = 1.0
	p.progress = 0.0
	p.continuous = false
	live.append(p)
	return p


func release(index: int, reason: StringName = &"expired") -> void:
	var p: Dictionary = live[index]
	var retired: Dictionary = p.get("cause", {})
	live.remove_at(index)
	p.hit.clear()
	p.elements.clear()
	p.triggers.clear()
	p.stack = null
	p.look = {}
	p.effect = {}
	p.trail = {}
	p.weapon = null
	p.bullet = null
	p.cause = {}
	p.launch = {}
	p.composition = {}
	idle.append(p)
	if not retired.is_empty() and cause_retired.is_valid():
		cause_retired.call(retired, reason)


func clear(reason: StringName = &"clear") -> void:
	while not live.is_empty():
		release(live.size() - 1, reason)


func construct_index(cause_id: int) -> int:
	for i in live.size():
		if live[i].kind == &"construct" and int(live[i].cause.get("cause_id", 0)) == cause_id:
			return i
	return -1
