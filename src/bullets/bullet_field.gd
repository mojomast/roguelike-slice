class_name BulletField
extends Node2D
## Every bullet in the game. Simulation is plain packed arrays (BulletPool),
## hits resolve through PhysicsServer2D (CombatSpace), and drawing is one
## MultiMeshInstance2D per active BulletDef/team pair. No node per bullet, ever.

enum Team { PLAYER = 0, ENEMY = 1 }

const PLAYER_CAPACITY := 1024
const ENEMY_CAPACITY := 3072

## Bullets outside this rect are culled.
var bounds := Rect2(-80, -80, 1440, 880)
## Player shots reflect off these top/bottom edges while shot_bounces is spent.
var play_bounds := Rect2(0, 0, 1280, 720)
## Rule source for a standalone field; otherwise the owning GameWorld's
## context supplies the current rules at step time.
var rules: RuleSet = null
var combat: CombatSpace
var pools: Array[BulletPool] = []
var spawned_total := 0
## Attributed secondary retirement goes directly to the live executor owner.
var cause_retired: Callable = Callable()
## Shots a generator asked to release after a delay. Flushed in step().
var _deferred: Array[Dictionary] = []

var _defs: Array[BulletDef] = []
var _def_lookup: Dictionary = {}
var _shapes: Array[RID] = []
var _layers: Array = []
## Bullets fired per BulletDef, used to advance the per-shot weave phase.
var _wave_shots: Dictionary = {}
## Cosmetic Fusion Core colour for the player team's bullets only.
var player_tint := PlayerShotTint.new()
## Render scratch kept between frames so drawing allocates nothing per frame.
var _buffers: Array[PackedFloat32Array] = []
var _counts := PackedInt32Array()
var _cursor := PackedInt32Array()
var _tints := PackedColorArray()
var _clarity := BulletClarity.new()


func setup(p_combat: CombatSpace) -> void:
	combat = p_combat
	pools = [
		BulletPool.new(Team.PLAYER, PLAYER_CAPACITY, combat, CombatSpace.Layer.PLAYER_SHOT, get_instance_id()),
		BulletPool.new(Team.ENEMY, ENEMY_CAPACITY, combat, CombatSpace.Layer.ENEMY_SHOT, get_instance_id()),
	]
	for pool in pools:
		pool.cause_retired = Callable(self, "_retire_cause")


func _ready() -> void:
	z_index = 40
	EventBus.skin_changed.connect(func(_id: String, _n: String) -> void: _refresh_looks())
	EventBus.fusion_changed.connect(_on_fusion_changed)
	EventBus.run_started.connect(func(_s: int) -> void: player_tint.reset())


func _on_fusion_changed(_essences: PackedStringArray, _absorbed: PackedStringArray, recipe_id: StringName) -> void:
	player_tint.set_recipe(recipe_id)


func _exit_tree() -> void:
	dispose()


func dispose() -> void:
	for p in pools:
		p.dispose()
	pools.clear()
	for s in _shapes:
		PhysicsServer2D.free_rid(s)
	_shapes.clear()


func def_count() -> int:
	return _defs.size()


func get_def(index: int) -> BulletDef:
	return _defs[index]


func def_index_of(def: BulletDef) -> int:
	if _def_lookup.has(def):
		return _def_lookup[def]
	var idx := _defs.size()
	_defs.append(def)
	_def_lookup[def] = idx
	var shape := PhysicsServer2D.circle_shape_create()
	PhysicsServer2D.shape_set_data(shape, def.radius)
	_shapes.append(shape)
	# Two lazy batch slots: a reflected enemy def may fly for both teams.
	_layers.append(null)
	_layers.append(null)
	return idx


func spawn(def: BulletDef, p: Vector2, v: Vector2, team: int) -> bool:
	return _spawn_with_metadata(def, p, v, team, -1.0, BulletPool.EMPTY_CAUSE)


func spawn_attributed(def: BulletDef, p: Vector2, v: Vector2, team: int,
		damage: float, cause: Dictionary) -> bool:
	return _spawn_with_metadata(def, p, v, team, damage, cause)


func _spawn_with_metadata(def: BulletDef, p: Vector2, v: Vector2, team: int,
		damage: float, cause: Dictionary) -> bool:
	var idx := def_index_of(def)
	var ph := 0.0
	if def.wave_amplitude != 0.0:
		var fired: int = int(_wave_shots.get(idx, 0))
		ph = def.wave_phase + def.wave_phase_step * float(fired)
		_wave_shots[idx] = fired + 1
	if pools[team].add(idx, _shapes[idx], p, v, ph, damage, cause) < 0:
		return false
	spawned_total += 1
	return true


func _retire_cause(cause: Dictionary, reason: StringName) -> void:
	if cause_retired.is_valid():
		cause_retired.call(cause, reason)


func set_serial_base(base: int) -> void:
	for pool in pools:
		pool.set_serial_base(base)


func count(team: int = -1) -> int:
	if team >= 0:
		return pools[team].count
	return pools[0].count + pools[1].count


func queue_spawn(def: BulletDef, p: Vector2, v: Vector2, team: int, delay: float) -> bool:
	if delay <= 0.0:
		return spawn(def, p, v, team)
	_deferred.append({"def": def, "p": p, "v": v, "team": team, "t": delay})
	return true


func queue_spawn_attributed(def: BulletDef, p: Vector2, v: Vector2, team: int,
		delay: float, cause: Dictionary) -> bool:
	if delay <= 0.0:
		return spawn_attributed(def, p, v, team, -1.0, cause)
	_deferred.append({"def": def, "p": p, "v": v, "team": team, "t": delay, "cause": cause})
	return true


func clear(team: int = -1) -> void:
	for p in pools:
		if team < 0 or p.team == team:
			p.clear()
	if team < 0:
		_deferred.clear()
		return
	var kept: Array[Dictionary] = []
	for item in _deferred:
		if int(item["team"]) != team:
			kept.append(item)
	_deferred = kept


func _flush_deferred(dt: float) -> void:
	var i := _deferred.size() - 1
	while i >= 0:
		var item: Dictionary = _deferred[i]
		var left := float(item["t"]) - dt
		if left <= 0.0:
			var def := item["def"] as BulletDef
			var pos: Vector2 = item["p"]
			var vel: Vector2 = item["v"]
			if item.has("cause"):
				spawn_attributed(def, pos, vel, int(item["team"]), -1.0, item["cause"] as Dictionary)
			else:
				spawn(def, pos, vel, int(item["team"]))
			_deferred.remove_at(i)
		else:
			item["t"] = left
			_deferred[i] = item
		i -= 1


func step(dt: float) -> void:
	_flush_deferred(dt)
	var bounce_limit := _bounce_limit()
	for pool in pools:
		var can_bounce := pool.team == Team.PLAYER and bounce_limit > 0
		var i := 0
		while i < pool.count:
			var d := _defs[pool.def_index[i]]
			var v := BulletFieldMath.step_velocity(pool.vel[i], d.turn_rate, d.accel, d.min_speed, dt)
			pool.vel[i] = v
			var motion := v * dt
			if d.wave_amplitude != 0.0:
				motion += BulletFieldMath.wave_motion(v, d.wave_amplitude, d.wave_frequency, pool.phase[i], pool.age[i], dt)
			pool.pos[i] += motion
			pool.age[i] += dt
			if can_bounce:
				_bounce_off_edges(pool, i, bounce_limit)
			if BulletFieldMath.expired_or_outside(pool.age[i], d.lifetime, pool.pos[i], bounds):
				pool.remove(i, &"expired")
				continue
			i += 1
		pool.write_transforms()


## Rules come from an explicit assignment (tests), else the GameWorld context
## this field lives under. Never from a hard node path.
func _current_rules() -> RuleSet:
	if rules != null:
		return rules
	var host := get_parent()
	if host == null:
		return null
	var context: Variant = host.get("ctx")
	if context == null:
		return null
	var found: Variant = context.get("rules")
	return found if found is RuleSet else null


func _bounce_limit() -> int:
	var source := _current_rules()
	return source.i("shot_bounces") if source != null else 0


## Turns a player bullet around at the play area's top or bottom edge while it
## still has reflections left. Left/right edges and lifetime still cull.
func _bounce_off_edges(pool: BulletPool, i: int, limit: int) -> void:
	var top := play_bounds.position.y
	var bottom := play_bounds.end.y
	var side := BulletFieldMath.vertical_bounce_side(pool.pos[i].y, pool.vel[i].y, top, bottom, pool.bounces[i], limit)
	if side == 0:
		return
	pool.pos[i].y = BulletFieldMath.reflected_y(pool.pos[i].y, top if side < 0 else bottom, side)
	pool.vel[i].y = -pool.vel[i].y
	pool.bounces[i] += 1


## Bullets of `team` overlapping a circle, as slot indices (sorted).
func overlapping(team: int, center: Vector2, radius: float) -> PackedInt32Array:
	var pool := pools[team]
	pool.sync()
	var out := PackedInt32Array()
	for hit in combat.overlap_circle(center, radius, _layer_of(team), 256):
		if hit.rid == pool.area and hit.shape < pool.count:
			out.append(hit.shape)
	return out


## Resolves bullets of `team` hitting a circular target. Non-piercing bullets
## are consumed; piercing ones hit each target once. Returns hits as
## [{position, damage, def}] in slot order.
func take_hits(team: int, center: Vector2, radius: float, target_id: int) -> Array:
	var pool := pools[team]
	var slots := overlapping(team, center, radius)
	var hits: Array = []
	var consumed := PackedInt32Array()
	for s in slots:
		var d := _defs[pool.def_index[s]]
		if d.pierce:
			if pool.last_hit[s] == target_id:
				continue
			pool.last_hit[s] = target_id
		else:
			consumed.append(s)
		hits.append({"position": pool.pos[s], "velocity": pool.vel[s],
			"damage": pool.damage_for(s, d.damage), "def": d,
			"serial": pool.serial[s], "cause": pool.causes[s]})
	_remove_slots(pool, consumed, &"hit")
	return hits


## Marks not-yet-grazed bullets inside the ring and returns how many.
func graze(team: int, center: Vector2, radius: float) -> int:
	var pool := pools[team]
	var n := 0
	for s in overlapping(team, center, radius):
		if pool.grazed[s] == 0 and _defs[pool.def_index[s]].grazeable:
			pool.grazed[s] = 1
			n += 1
	return n


## Removes every bullet of `team` within radius; returns their positions.
func cancel_in_radius(team: int, center: Vector2, radius: float) -> PackedVector2Array:
	var pool := pools[team]
	var slots := overlapping(team, center, radius)
	var out := PackedVector2Array()
	for s in slots:
		out.append(pool.pos[s])
	_remove_slots(pool, slots, &"cancel")
	return out


func cancel_all(team: int) -> PackedVector2Array:
	var pool := pools[team]
	var out := pool.pos.slice(0, pool.count)
	pool.clear()
	return out


## Removes every bullet of `team` for which hit(position) is true; returns
## their positions.
func remove_where(team: int, hit: Callable) -> PackedVector2Array:
	var pool := pools[team]
	var out := PackedVector2Array()
	var i := 0
	while i < pool.count:
		if hit.call(pool.pos[i]):
			out.append(pool.pos[i])
			pool.remove(i)
			continue
		i += 1
	return out


func _remove_slots(pool: BulletPool, slots: PackedInt32Array, reason: StringName = &"removed") -> void:
	slots.sort()
	for k in range(slots.size() - 1, -1, -1):
		pool.remove(slots[k], reason)


func _layer_of(team: int) -> int:
	return CombatSpace.Layer.PLAYER_SHOT if team == Team.PLAYER else CombatSpace.Layer.ENEMY_SHOT


# --- Rendering -----------------------------------------------------------

func _process(delta: float) -> void:
	player_tint.advance(delta)
	sync_render()


func combat_density() -> float:
	if pools.is_empty():
		return 0.0
	return smoothstep(16.0, 120.0, float(count(Team.ENEMY)))


func sync_render() -> void:
	if _clarity.refresh():
		_refresh_looks()
	var density := combat_density()
	var opacity := lerpf(0.68, 0.30, density) if AccessibilityOptions.clarity_on() else lerpf(1.0, 0.46, density)
	var n := _layers.size()
	if _counts.size() != n:
		_counts.resize(n)
		_cursor.resize(n)
		_tints.resize(n)
		_buffers.resize(n)
	_counts.fill(0)
	_cursor.fill(0)
	for pool in pools:
		for i in pool.count:
			_counts[pool.def_index[i] * 2 + pool.team] += 1
	var fused := player_tint.is_active()
	for d in n:
		if _counts[d] == 0:
			continue
		var layer := _layer_for(d, _counts[d])
		var floats := layer.multimesh.instance_count * 12
		if _buffers[d].size() != floats:
			var grown := PackedFloat32Array()
			grown.resize(floats)
			_buffers[d] = grown
		var textured := layer.material == null
		var color := Color.WHITE if textured else _defs[d >> 1].color
		if d % 2 == Team.PLAYER:
			if fused:
				color = player_tint.apply(color, textured)
			color.a *= opacity
		_tints[d] = color
	for pool in pools:
		for i in pool.count:
			var d := pool.def_index[i] * 2 + pool.team
			var def := _defs[pool.def_index[i]]
			var tint := _tints[d]
			var v := pool.vel[i]
			var t := Transform2D(v.angle(), def.visual_size, 0.0, pool.pos[i])
			var o := _cursor[d] * 12
			_cursor[d] += 1
			var buf := _buffers[d]
			buf[o] = t.x.x
			buf[o + 1] = t.y.x
			buf[o + 3] = t.origin.x
			buf[o + 4] = t.x.y
			buf[o + 5] = t.y.y
			buf[o + 7] = t.origin.y
			buf[o + 8] = tint.r
			buf[o + 9] = tint.g
			buf[o + 10] = tint.b
			buf[o + 11] = tint.a
	for d in n:
		if _layers[d] == null:
			continue
		var mm: MultiMesh = _layers[d].multimesh
		if _counts[d] > 0:
			mm.buffer = _buffers[d]
		mm.visible_instance_count = _counts[d]


## Instance colour last written for slot `n` of a bullet type's MultiMesh
## (read back from the render buffer; the headless server keeps no copy).
func instance_color(def: BulletDef, n: int = 0) -> Color:
	if not _def_lookup.has(def):
		return Color(0, 0, 0, 0)
	var d: int = int(_def_lookup[def]) * 2
	if d >= _buffers.size() or n < 0:
		return Color(0, 0, 0, 0)
	if n >= _counts[d]:
		n -= _counts[d]
		d += 1
	if n >= _counts[d]:
		return Color(0, 0, 0, 0)
	var buf := _buffers[d]
	var o := n * 12
	return Color(buf[o + 8], buf[o + 9], buf[o + 10], buf[o + 11])


func _layer_for(d: int, needed: int) -> MultiMeshInstance2D:
	var layer: MultiMeshInstance2D = _layers[d]
	if layer == null:
		layer = MultiMeshInstance2D.new()
		layer.name = "Bullets_%s_%d" % [_defs[d >> 1].id, d % 2]
		layer.z_index = 10 if d % 2 == Team.ENEMY else 0
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_2D
		mm.use_colors = true
		var quad := QuadMesh.new()
		quad.size = Vector2.ONE
		mm.mesh = quad
		mm.instance_count = 64
		layer.multimesh = mm
		add_child(layer)
		_layers[d] = layer
		_apply_look(d)
	var mm2 := layer.multimesh
	if needed > mm2.instance_count:
		var n := mm2.instance_count
		while n < needed:
			n *= 2
		mm2.instance_count = n
	return layer


## Skin PNG if the active style has one, otherwise the def's procedural
## material (tracer/orb shader) with an over-bright tint for glow.
func _apply_look(d: int) -> void:
	var layer: MultiMeshInstance2D = _layers[d]
	if layer == null:
		return
	var def := _defs[d >> 1]
	var entry := SkinLibrary.lookup(def.sprite_key)
	if d % 2 == Team.ENEMY:
		layer.texture = null if entry.is_empty() else entry.texture
		_clarity.configure(layer, def)
	elif not entry.is_empty():
		layer.texture = entry.texture
		layer.material = null
		layer.modulate = Color(1.3, 1.3, 1.3)
	else:
		var k := VfxBus.overbright()
		layer.texture = null
		layer.material = def.material if def.material else preload("res://assets/vfx/materials/bullet_orb.tres")
		layer.modulate = Color(k, k, k)


func _refresh_looks() -> void:
	for d in _layers.size():
		_apply_look(d)
