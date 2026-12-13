class_name BehaviorDriver
extends Node
## Runs one data-selected behaviour on an enemy during a real run.
## WorldContext.drive_behaviors stays false in enemy-def fixtures, so those
## tests still see the authored MoveDef and emitter. GameWorld turns it on.

const EXIT_VELOCITY := Vector2(-280.0, 0.0)
## Curve dives end on the captured player point. Peel off before that so
## the arc is visible and the body does not camp on the ship.
const CURVE_LEAVE := 0.7

var behavior_id: StringName = &""
var steps := 0
var fires := 0
var retired := false

var _params: Dictionary = {}
var _generated: PatternDef
var _behavior: RefCounted
var _pattern_ready := false
var _age := 0.0
var _rng := RandomNumberGenerator.new()
var _rng_ready := false

static var _flock_world := 0
static var _flock_tick := -1
static var _flock_batch: Dictionary = {}


func setup_from(def: EnemyDef) -> void:
	behavior_id = def.behavior_id
	_params = def.behavior_params.duplicate(true)
	_generated = def.generated_pattern
	_behavior = _make(behavior_id, _params)


func tick(dt: float, world: WorldContext) -> void:
	if retired or world == null or not world.drive_behaviors:
		return
	var body := get_parent() as Entity
	if body == null:
		return
	steps += 1
	_age += dt
	_ensure_rng(body, world)
	_apply_pattern(body)
	if behavior_id == &"flock":
		_tick_flock(body, world, dt)
		return
	if _behavior == null:
		return
	var ctx := _context(body, world)
	var result := _step(ctx, dt)
	_apply_motion(body, result, dt)
	if bool(result.get("fire", false)):
		_fire(body, world)
	if _should_retire(result):
		_retire(body)


func _make(id: StringName, params: Dictionary) -> RefCounted:
	match id:
		&"strafe":
			var strafe := StrafeBehavior.new()
			strafe.setup(params)
			return strafe
		&"charge":
			var charge := ChargeBehavior.new()
			charge.setup(params)
			return charge
		&"curve_dive":
			return CurveDiveBehavior.new(
				_num(params, "duration", CurveDiveBehavior.DEFAULT_DURATION),
				Vector2(_num(params, "control_x", CurveDiveBehavior.DEFAULT_CONTROL_OFFSET.x),
					_num(params, "control_y", CurveDiveBehavior.DEFAULT_CONTROL_OFFSET.y)))
		&"sniper_orbit":
			return SniperOrbitBehavior.new(
				_num(params, "radius", SniperOrbitBehavior.DEFAULT_RADIUS),
				_num(params, "period", SniperOrbitBehavior.DEFAULT_PERIOD),
				_num(params, "fire_interval", SniperOrbitBehavior.DEFAULT_FIRE_INTERVAL))
		&"regroup":
			var regroup := RegroupBehavior.new(
				_num(params, "threshold", RegroupBehavior.DEFAULT_THRESHOLD),
				_num(params, "multiplier", RegroupBehavior.DEFAULT_SPEED_MULTIPLIER),
				_num(params, "speed", RegroupBehavior.DEFAULT_BASE_SPEED))
			return regroup
		_:
			return null


func _context(body: Entity, world: WorldContext) -> RefCounted:
	var ctx := Context.new()
	ctx.position = body.position
	ctx.pos = body.position
	ctx.player_pos = world.player_pos
	ctx.bounds = world.bounds
	ctx.rng = _rng
	var health := body.health()
	ctx.hp_ratio = health.fraction() if health != null else 1.0
	var retreat_dx := _num(_params, "retreat_dx", 220.0)
	ctx.retreat_pos = Vector2(minf(body.position.x + retreat_dx, world.bounds.end.x - 30.0), body.position.y)
	return ctx


func _step(ctx: RefCounted, dt: float) -> Dictionary:
	var bag := {
		"pos": (ctx as Context).pos,
		"position": (ctx as Context).position,
		"player_pos": (ctx as Context).player_pos,
		"bounds": (ctx as Context).bounds,
		"rng": _rng,
		"hp_ratio": (ctx as Context).hp_ratio,
		"retreat_pos": (ctx as Context).retreat_pos,
	}
	if _behavior is EnemyBehavior:
		return (_behavior as EnemyBehavior).step(bag, dt)
	if _behavior is CurveDiveBehavior:
		return (_behavior as CurveDiveBehavior).step(ctx, dt)
	if _behavior is SniperOrbitBehavior:
		return (_behavior as SniperOrbitBehavior).step(ctx, dt)
	if _behavior is RegroupBehavior:
		return (_behavior as RegroupBehavior).step(ctx, dt)
	return {"velocity": Vector2.ZERO, "fire": false, "done": false}


func _apply_motion(body: Entity, result: Dictionary, dt: float) -> void:
	var mover := body.get_component(Mover) as Mover
	var velocity: Vector2 = result.get("velocity", Vector2.ZERO)
	if behavior_id == &"strafe":
		if mover != null:
			mover.held = false
		body.position.y += velocity.y * dt
		return
	if behavior_id == &"regroup" and _behavior is RegroupBehavior:
		if (_behavior as RegroupBehavior).state() == RegroupBehavior.State.ADVANCE:
			if mover != null:
				mover.held = false
			return
	if mover != null:
		mover.held = true
	body.position += velocity * dt


func _apply_pattern(body: Entity) -> void:
	if _pattern_ready or _generated == null:
		return
	_pattern_ready = true
	var emitter := body.get_component(Emitter) as Emitter
	if emitter == null:
		return
	emitter.patterns = [_generated] as Array[PatternDef]


func _fire(body: Entity, world: WorldContext) -> void:
	fires += 1
	if _generated == null or world.bullets == null:
		return
	if body.get_component(Emitter) != null:
		return
	var scale := world.rules.f("bullet_speed_mult") * world.bullet_speed_scale
	PatternRunner.fire(_generated, world.bullets, BulletField.Team.ENEMY, body.global_position,
		world.player_pos, 0.0, world.rank, scale, world.rng)


func _should_retire(result: Dictionary) -> bool:
	if bool(result.get("done", false)):
		return true
	if _behavior is CurveDiveBehavior:
		var duration := (_behavior as CurveDiveBehavior).duration
		return _age >= duration * CURVE_LEAVE
	if _behavior is SniperOrbitBehavior:
		var life := _num(_params, "life_s", 0.0)
		return life > 0.0 and _age >= life
	return false


func _retire(body: Entity) -> void:
	retired = true
	var mover := body.get_component(Mover) as Mover
	if mover == null:
		return
	var exit := MoveDef.new()
	exit.kind = MoveDef.Kind.LINEAR
	exit.velocity = EXIT_VELOCITY
	mover.set_move(exit)
	mover.held = false


func _tick_flock(body: Entity, world: WorldContext, dt: float) -> void:
	var mover := body.get_component(Mover) as Mover
	if mover != null:
		mover.held = true
	var wid := world.get_instance_id()
	if _flock_world != wid or _flock_tick != world.tick:
		_flock_world = wid
		_flock_tick = world.tick
		_flock_batch = {}
	var key := String(body.entity_id)
	if not _flock_batch.has(key):
		_flock_batch[key] = _flock_step(body, world, dt)
	var pack: Dictionary = _flock_batch[key]
	var mates: Array = pack["mates"]
	var nxt: Array = pack["next"]
	var slot := mates.find(body)
	if slot < 0 or slot >= nxt.size():
		return
	var state: Dictionary = nxt[slot]
	body.position = state["pos"]
	body.set_meta(&"flock_vel", state["vel"])


func _flock_step(body: Entity, world: WorldContext, dt: float) -> Dictionary:
	var mates: Array[Entity] = []
	for e in world.enemies:
		if e == null or e.dead:
			continue
		var def := e.def as EnemyDef
		if def != null and def.behavior_id == &"flock" and def.id == body.entity_id:
			mates.append(e)
	mates.sort_custom(func(a: Entity, b: Entity) -> bool: return a.serial < b.serial)
	var agents: Array = []
	for e in mates:
		var cruise := Vector2(-220.0, 0.0)
		var def := e.def as EnemyDef
		if def != null and def.move != null:
			cruise = def.move.velocity
		var vel: Vector2 = e.get_meta(&"flock_vel", cruise)
		agents.append({"pos": e.position, "vel": vel})
	var params := _params.duplicate()
	var target := Vector2(world.bounds.position.x - 80.0, body.position.y)
	var nxt: Array = FlockBehavior.step_all(agents, target, params, dt)
	return {"mates": mates, "next": nxt}


func _ensure_rng(body: Entity, world: WorldContext) -> void:
	if _rng_ready:
		return
	_rng_ready = true
	var salt := "behavior:%s:%d" % [String(body.entity_id), body.serial]
	if world.rng != null:
		_rng.seed = world.rng.child(salt).seed_value
	else:
		_rng.seed = 1


static func _num(params: Dictionary, key: String, fallback: float) -> float:
	return float(params.get(key, fallback))


class Context:
	extends RefCounted
	var position := Vector2.ZERO
	var pos := Vector2.ZERO
	var player_pos := Vector2.ZERO
	var bounds := Rect2()
	var hp_ratio := 1.0
	var retreat_pos := Vector2.ZERO
	var rng: RandomNumberGenerator
