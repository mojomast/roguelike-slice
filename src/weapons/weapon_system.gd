class_name WeaponSystem
extends Node
## Fires the player's weapons each tick from the ship and every option.
## Which weapons are active comes from the power bar plus rule-driven slot
## wiring, so drafting "Rail Driver" turns the Laser slot into a rail gun
## without touching this code. All hits go through the CombatSpace.

const BEAM_PROBE_OFFSETS: Array[float] = [-0.33, 0.0, 0.33]

var missiles: MissileSwarm
var shots_fired := 0
var hits_landed := 0

var _cooldowns: Dictionary = {}
var _beam_handles: Array[int] = []
var _beam_weapon: StringName = &""
var _impact_timer := 0.0
var _chain_seed := 0


func setup(spawn_root: Node2D) -> void:
	missiles = MissileSwarm.new()
	missiles.name = "Missiles"
	spawn_root.add_child(missiles)


func main_weapon(bar: PowerBar) -> WeaponDef:
	return WeaponLibrary.get_weapon(bar.weapon_for_group(&"main", "shot_weapon"))


func missile_weapon(bar: PowerBar) -> WeaponDef:
	if bar.level(&"missile") <= 0:
		return null
	return WeaponLibrary.get_weapon(StringName(bar.rules.s("missile_weapon")))


func update(dt: float, world: WorldContext, firing: bool, origins: Array[Vector2], bar: PowerBar) -> void:
	for id in _cooldowns:
		_cooldowns[id] = float(_cooldowns[id]) - dt
	var main := main_weapon(bar)
	var beam_active := false
	if firing and main != null:
		if main.kind == WeaponDef.Kind.BEAM:
			beam_active = true
			_tick_beam(dt, world, main, _origins_for(main, origins))
		elif _ready_to_fire(main, world):
			_fire(main, world, _origins_for(main, origins))
		var missile := missile_weapon(bar)
		if missile and _ready_to_fire(missile, world):
			_fire(missile, world, [origins[0]])
	if not beam_active:
		stop_beams()
	if missiles:
		missiles.tick(dt, world)


func stop_beams() -> void:
	for h in _beam_handles:
		VFX.stop(h)
	_beam_handles.clear()
	_beam_weapon = &""


func _origins_for(w: WeaponDef, origins: Array[Vector2]) -> Array[Vector2]:
	if w.options_fire:
		return origins
	return [origins[0]]


func _ready_to_fire(w: WeaponDef, world: WorldContext) -> bool:
	if float(_cooldowns.get(w.id, 0.0)) > 0.0:
		return false
	_cooldowns[w.id] = w.cooldown / maxf(0.1, world.rules.f("fire_rate_mult"))
	return true


func _fire(w: WeaponDef, world: WorldContext, origins: Array[Vector2]) -> void:
	shots_fired += 1
	match w.kind:
		WeaponDef.Kind.PROJECTILE:
			for o in origins:
				PatternRunner.fire(w.pattern, world.bullets, BulletField.Team.PLAYER, o, o + Vector2.RIGHT * 100.0)
		WeaponDef.Kind.RAIL:
			for o in origins:
				_fire_rail(w, world, o)
		WeaponDef.Kind.CHAIN:
			for o in origins:
				_fire_chain(w, world, o)
		WeaponDef.Kind.MISSILE:
			var n := maxi(1, world.rules.i("missile_count"))
			for k in n:
				var spread := (k - (n - 1) * 0.5) * 0.35
				missiles.launch(w, origins[0] + Vector2(0, 10), Vector2.from_angle(0.6 + spread))
	if w.muzzle_vfx != &"":
		VFX.play(w.muzzle_vfx, origins[0] + Vector2(18, 0))
	if w.sound != "":
		EventBus.sound_requested.emit(w.sound, 1.0)
	EventBus.player_fired.emit(w.id, origins[0])


# --- Beam ------------------------------------------------------------------

func _tick_beam(dt: float, world: WorldContext, w: WeaponDef, origins: Array[Vector2]) -> void:
	if _beam_weapon != w.id:
		stop_beams()
		_beam_weapon = w.id
	while _beam_handles.size() < origins.size():
		_beam_handles.append(VFX.play(w.beam_vfx, origins[_beam_handles.size()]))
	while _beam_handles.size() > origins.size():
		VFX.stop(_beam_handles.pop_back())
	var width := w.width * world.rules.f("laser_width_mult")
	_impact_timer -= dt
	var spark := _impact_timer <= 0.0
	if spark:
		_impact_timer = 0.06
	for i in origins.size():
		var o := origins[i]
		var hit := _beam_probe(world, o, w.max_range, width)
		var length: float = hit.get("distance", w.max_range)
		VFX.set_param(_beam_handles[i], &"position", o)
		VFX.set_param(_beam_handles[i], &"length", length)
		VFX.set_param(_beam_handles[i], &"width", width)
		if hit.has("hitbox"):
			var hb: Hitbox = hit.hitbox
			var at: Vector2 = o + Vector2(length, 0)
			if hb.is_damageable():
				world.damage(hb, w.damage * dt * world.rules.f("damage_mult") * hb.damage_mult, at)
				hits_landed += 1
			if spark and w.impact_vfx != &"":
				VFX.play(w.impact_vfx if hb.is_damageable() else &"armor_spark", at, {"rotation": PI})
	if spark:
		EventBus.player_fired.emit(w.id, origins[0])


## Nearest hitbox crossed by any of three parallel rays across the beam.
func _beam_probe(world: WorldContext, o: Vector2, reach: float, width: float) -> Dictionary:
	var best := {}
	for k in BEAM_PROBE_OFFSETS:
		var from := o + Vector2(0, k * width)
		var hit := world.combat.raycast(from, from + Vector2(reach, 0), CombatSpace.Layer.ENEMY_HURT)
		if hit.is_empty():
			continue
		var d: float = hit.position.x - from.x
		if best.is_empty() or d < best.distance:
			var hb := instance_from_id(hit.collider_id) as Hitbox
			if hb:
				best = {"distance": maxf(d, 0.0), "hitbox": hb}
	return best


# --- Rail ------------------------------------------------------------------

func _fire_rail(w: WeaponDef, world: WorldContext, o: Vector2) -> void:
	var to := o + Vector2(w.max_range, 0)
	var width := w.width * world.rules.f("laser_width_mult")
	var hit_entities := {}
	for hit in world.combat.overlap_segment(o, to, width, CombatSpace.Layer.ENEMY_HURT):
		var hb := instance_from_id(hit.collider_id) as Hitbox
		if hb == null or not hb.is_damageable() or hit_entities.has(hb.entity()):
			continue
		hit_entities[hb.entity()] = true
		var at := Vector2(hb.global_position.x, o.y)
		world.damage(hb, w.damage * world.rules.f("damage_mult") * hb.damage_mult, at)
		hits_landed += 1
		if w.impact_vfx != &"":
			VFX.play(w.impact_vfx, at)
	VFX.play(w.beam_vfx, o, {"length": w.max_range, "target_pos": to})


# --- Chain lightning ----------------------------------------------------

func _fire_chain(w: WeaponDef, world: WorldContext, o: Vector2) -> void:
	var points := PackedVector2Array([o])
	var visited := {}
	var from := o
	var reach := w.chain_range * 1.8
	for hop in w.chain_hops + 1:
		var next: Hitbox = null
		for hb in world.targets_near(from, reach):
			if visited.has(hb.entity()) or hb.global_position.x < o.x - 24.0:
				continue
			next = hb
			break
		if next == null:
			break
		visited[next.entity()] = true
		points.append(next.global_position)
		world.damage(next, w.damage * world.rules.f("damage_mult") * next.damage_mult, next.global_position)
		hits_landed += 1
		if w.impact_vfx != &"":
			VFX.play(w.impact_vfx, next.global_position)
		from = next.global_position
		reach = w.chain_range
	if points.size() == 1:
		points.append(o + Vector2(110, sin(world.tick * 0.7) * 30.0))
	_chain_seed += 1
	VFX.play(w.beam_vfx, o, {"points": points, "seed": _chain_seed})


func _exit_tree() -> void:
	stop_beams()
