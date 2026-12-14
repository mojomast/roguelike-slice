class_name WeavePlayback
extends RefCounted
## Read-only render adapter. WEAVE-1 exposes a pooled sim, not per-projectile
## nodes or a reaction signal. Sample it after physics, never re-simulate a
## volley or run extra target queries. Keep private pool access confined here.

const SLOTS := LayerBalance.MAX_PROJECTILES
const BASE_LIMIT := 64
const HISTORY := 256
var _fire_ticks := PackedInt64Array()
var _volleys: Array[WeaveLook] = []
var _rounds: Array[WeaveLook] = []
var _tick := -1
var _ages := PackedFloat32Array()
var _hits := PackedInt32Array()
var _bounces := PackedInt32Array()
var _last := PackedVector2Array()
var _looks: Array[WeaveLook] = []
var _cursor := 0
var _source := 0
var _contact := Vector2.ZERO
var _contacts := PackedVector2Array()
var _contact_count := 0
var player := Vector2.ZERO
var _reactions: Dictionary = {}


func _init() -> void:
	_fire_ticks.resize(HISTORY)
	_volleys.resize(HISTORY)
	_rounds.resize(HISTORY)
	_ages.resize(SLOTS)
	_hits.resize(SLOTS)
	_bounces.resize(SLOTS)
	_last.resize(SLOTS)
	_looks.resize(SLOTS)
	_contacts.resize(SLOTS)
	reset()


func reset() -> void:
	_fire_ticks.fill(-1)
	_volleys.fill(null)
	_rounds.fill(null)
	_tick = -1
	_reset_slots()


func _reset_slots() -> void:
	_ages.fill(-1.0)
	_hits.fill(0)
	_looks.fill(null)
	_cursor = 0
	_source = 0
	_contact = Vector2.ZERO


func primary() -> StringName:
	var system := WeavePresenter._active
	return system.fusion.primary if is_instance_valid(system) else &""


func fired(look: WeaveLook, projectile: bool) -> void:
	if WeavePresenter._world:
		remember(WeavePresenter._world.tick, look, projectile)


## BulletPool swap-removes slots and several variants use the same BulletDef.
## Use the fixed-step birth tick, not the current slot index or current gun.
## Only the first fire per tick can arm a woven volley (VOLLEY_GAP).
func remember(tick: int, look: WeaveLook, projectile: bool) -> void:
	var i := tick % HISTORY
	if _fire_ticks[i] != tick:
		_fire_ticks[i] = tick
		_volleys[i] = look
		_rounds[i] = null
	if projectile:
		_rounds[i] = look


func at_birth(tick: int, woven: bool) -> WeaveLook:
	if tick < 0 or _fire_ticks[tick % HISTORY] != tick:
		return null
	return _volleys[tick % HISTORY] if woven else _rounds[tick % HISTORY]


func refresh_palette() -> void:
	_reactions.clear()
	for pair in LayerLibrary.reactions():
		_reactions[pair.id] = WeaveLook.resolve(&"shot", PackedStringArray([pair.a, pair.b]))


func draw(batch: WeaveBatch, bursts: WeaveBursts, main: WeaveLook, by_gun: Dictionary) -> void:
	var system := WeavePresenter._active
	var world := WeavePresenter._world
	if not is_instance_valid(system) or not system.is_inside_tree() or world == null:
		return
	player = world.player_pos
	_tick = world.tick
	if system.weave_sim.live_count > SLOTS / 2:
		batch.detail = false
	sample(system.weave_sim, batch, bursts, main)
	if bursts.intensity == 0:
		return
	if is_instance_valid(world.bullets):
		base_shots(batch, world.bullets, by_gun)
	if is_instance_valid(system.missiles):
		for missile: MissileSwarm.Missile in system.missiles.live:
			if batch.count >= WeaveBatch.SHOT_BUDGET:
				break
			var look: WeaveLook = by_gun.get(missile.weapon.id)
			if look:
				WeaveStrokes.dart(batch, look, missile.position, missile.rotation, 0.9, false)
	for ring in system.ripples:
		if batch.count >= WeaveBatch.SHOT_BUDGET:
			break
		batch.arc(ring.position, ring.radius, -main.fan, main.fan * 2, 2.5, main.head)


func base_shots(batch: WeaveBatch, field: BulletField, by_gun: Dictionary) -> void:
	if field.pools.is_empty():
		return
	var bullets := field.pools[BulletField.Team.PLAYER]
	var limit := BASE_LIMIT if batch.detail else 20
	for i in mini(limit, bullets.count):
		var def := field.get_def(bullets.def_index[i])
		# BulletField steps after player fire; LayerSim steps before it.
		var look := at_birth(_tick + 1 - roundi(bullets.age[i] * 60.0), false)
		if look == null:
			look = by_gun.get(def)
		if look:
			WeaveStrokes.dart(batch, look, bullets.pos[i], bullets.vel[i].angle(), 1.0, false)


## Split children retain their parent's contact position as their origin,
## even if the parent retired or occupies a later slot in the same tick.
func _owner(sim: LayerSim, shot: WeaveShot) -> WeaveLook:
	if shot.depth == 0:
		return at_birth(_tick - roundi(shot.age * 60.0), true)
	for i in SLOTS:
		var parent := sim._pool[i]
		if parent.depth + 1 != shot.depth or parent.hit.is_empty() or parent.pos != shot.origin:
			continue
		if _looks[i] and parent.age >= _ages[i]:
			return _looks[i]
		return _owner(sim, parent)
	return null


func sample(sim: LayerSim, batch: WeaveBatch, bursts: WeaveBursts, main: WeaveLook) -> void:
	if sim.get_instance_id() != _source or sim.reaction_ids.size() < _cursor:
		_reset_slots()
		_source = sim.get_instance_id()
	_contact_count = 0
	for i in SLOTS:
		var shot := sim._pool[i]
		# A retired slot retains its hit book until the next allocation. Read
		# that final contact too, including shots that died on their first tick.
		if not shot.alive and _ages[i] < 0 and shot.hit.size() == _hits[i] and shot.pos == _last[i]:
			continue
		var fresh := _ages[i] < 0 or shot.age + 0.0001 < _ages[i]
		if fresh:
			var owner := _owner(sim, shot)
			_looks[i] = owner if owner else main
			_hits[i] = 0
		var look := _looks[i]
		var delta := shot.pos - _last[i]
		var angle := shot.vel.angle() if fresh or delta.is_zero_approx() else delta.angle()
		if shot.alive and bursts.intensity > 0:
			var scale := 0.64 if shot.depth > 0 else 1.0
			WeaveStrokes.dart(batch, look, shot.pos, angle, scale)
			if not fresh and shot.bounces < _bounces[i]:
				bursts.emit(&"bounce", look, shot.pos)
			if not fresh and batch.detail and shot.homing > 0 and delta.length_squared() > 1:
				batch.line(_last[i], shot.pos, 2, look.tail)
		if shot.hit.size() > maxi(_hits[i], 1 if shot.phased else 0):
			_contact = shot.pos
			_contacts[_contact_count] = shot.pos
			_contact_count += 1
			for trigger in shot.triggers:
				bursts.emit(&"trigger", look, shot.pos, trigger, player)
		_hits[i] = shot.hit.size()
		_last[i] = shot.pos
		_bounces[i] = shot.bounces
		_ages[i] = shot.age if shot.alive else -1.0
	# The log contains confirmed reactions, not every potential element pair.
	# Multiple procs can share a contact. Their source ids aren't published;
	# distribute simultaneous bursts over this frame's contacts in pool order.
	var pending := sim.reaction_ids.size() - _cursor
	for j in mini(pending, WeaveBursts.MAX_EMITTERS):
		var id := sim.reaction_ids[_cursor + j]
		var reaction := LayerLibrary.reaction_for_id(id)
		var at := _contacts[j * _contact_count / pending] if _contact_count else _contact
		if reaction and at != Vector2.ZERO:
			bursts.emit(&"reaction", _reactions.get(id, main), at, id, player, reaction.radius)
	_cursor = sim.reaction_ids.size()
