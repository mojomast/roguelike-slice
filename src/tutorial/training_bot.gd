class_name TrainingBot
extends RefCounted
## Scripted pilot for `--training-demo` and the training tests. It plays the
## current lesson with human-paced inputs so a capture shows every mechanic,
## reading only the lesson id, the world and the practice state. Checks stay
## with TutorialDrills, so the bot passes a lesson only by doing it for real.

## Pause before acting, so the prompt reads on film.
const REACT_S := 0.6
const PARRY_AT := 42.0
const PARRY_RETRY_S := 0.55
const TYPE_EVERY_S := 0.14
const LOCK_SPOT := Vector2(330, 360)
const LOCK_HOLD_S := 1.4

var range: TutorialRange
var _lesson := ""
var _t := 0.0
var _last_press := -10.0
var _done_once := false
var _tab_step := 0


func read(world: WorldContext, can_activate: bool) -> PlayerIntent:
	var intent := PlayerIntent.new()
	if range == null or range.drills.world == null:
		return intent
	var lesson := range.current_lesson()
	if lesson != _lesson:
		_lesson = lesson
		_t = 0.0
		_last_press = -10.0
		_done_once = false
		_tab_step = 0
	_t += world.dt
	if _t < REACT_S:
		return intent
	var gw := range.drills.world
	var ship := world.player_pos
	match lesson:
		"move":
			intent.move = Vector2(1.0, -0.4)
		"shoot":
			intent.fire = true
			intent.move = _align_y(ship, _first_drone(gw, ship))
		"dash":
			intent.move = Vector2(0.0, 0.6)
			intent.dash = _once()
		"parry":
			_parry(intent, gw, ship)
		"charge":
			intent.charge = _t < REACT_S + HoldAction.HOLD_S + 0.2
		"lock_on":
			intent.move = _toward(ship, LOCK_SPOT)
			var settled := ship.distance_to(LOCK_SPOT) < 12.0
			intent.lock_on = settled and _press_window(LOCK_HOLD_S)
		"bomb":
			intent.bomb = _once()
		"swap":
			_swap(intent, gw, ship)
		"mod":
			_mod(intent, gw, ship, can_activate)
		"fusion":
			if _bar_phase() == 0:
				intent.power = can_activate and _pulse(0.4)
			else:
				_hunt(intent, gw, ship)
		"essence":
			if _bar_phase() == 0:
				_hunt(intent, gw, ship)
			else:
				_chase_pickup(intent, gw, ship)
		"weave":
			if _bar_phase() == 0:
				intent.fire = true
				_chase_pickup(intent, gw, ship)
			else:
				_hunt(intent, gw, ship)
		"shield":
			if _bar_phase() == 0:
				intent.power = can_activate and _pulse(0.4)
		"type":
			_type(gw)
		"stage":
			_tabs()
	return intent


func _parry(intent: PlayerIntent, gw: GameWorld, ship: Vector2) -> void:
	var shot := _nearest_shot(gw, ship)
	if shot == Vector2.INF:
		return
	var d := ship.distance_to(shot)
	if d > PARRY_AT + 30.0:
		intent.move = _toward(ship, shot + Vector2(-PARRY_AT, 0))
	if d <= PARRY_AT and _t - _last_press >= PARRY_RETRY_S:
		_last_press = _t
		intent.parry = true


func _swap(intent: PlayerIntent, gw: GameWorld, ship: Vector2) -> void:
	intent.fire = true
	intent.move = _align_y(ship, _first_drone(gw, ship))
	if range.drills.swap.swapped or not _once():
		return
	if range.drills.swap.uses_rack:
		intent.set("swap", true)
	else:
		range.drills.on_swap_pressed()


func _mod(intent: PlayerIntent, gw: GameWorld, ship: Vector2, can_activate: bool) -> void:
	if _bar_phase() == 1:
		intent.power = can_activate and _pulse(0.4)
		return
	_chase_pickup(intent, gw, ship)


func _hunt(intent: PlayerIntent, gw: GameWorld, ship: Vector2) -> void:
	intent.fire = true
	intent.move = _align_y(ship, _first_drone(gw, ship))


func _bar_phase() -> int:
	return range.drills.bar.phase


func _chase_pickup(intent: PlayerIntent, gw: GameWorld, ship: Vector2) -> void:
	var best := Vector2.INF
	for capsule in gw.pickups.live:
		if is_instance_valid(capsule) and ship.distance_to(capsule.position) < ship.distance_to(best):
			best = capsule.position
	if best != Vector2.INF:
		intent.move = _toward(ship, best)


func _type(gw: GameWorld) -> void:
	var typing := gw.typing
	if typing == null or not typing.is_active() or typing.engine() == null or typing.input == null:
		return
	if _t - _last_press < TYPE_EVERY_S:
		return
	var engine := typing.engine()
	var id := engine.locked()
	if id < 0:
		var ids := engine.targets()
		if ids.is_empty():
			return
		id = ids[0]
	var word := engine.text(id)
	var at := engine.progress(id)
	if at >= word.length():
		return
	_last_press = _t
	var key := InputEventKey.new()
	key.pressed = true
	key.unicode = word.unicode_at(at)
	typing.input.handle_event(key)


func _tabs() -> void:
	if _tab_step == 0:
		range.drills.on_tab(-1)
		_tab_step = 1
		_last_press = _t
	elif _tab_step == 1 and _t - _last_press > 0.5:
		range.drills.on_tab(1)
		_tab_step = 2


func _once() -> bool:
	if _done_once:
		return false
	_done_once = true
	return true


func _pulse(every: float) -> bool:
	if _t - _last_press < every:
		return false
	_last_press = _t
	return true


## True for `hold_s` after the first call, then false so a hold releases.
func _press_window(hold_s: float) -> bool:
	if _last_press < 0.0:
		_last_press = _t
	return _t - _last_press < hold_s


func _first_drone(gw: GameWorld, ship: Vector2) -> Vector2:
	for e in gw.ctx.enemies:
		if not e.dead:
			return e.position
	return ship


func _nearest_shot(gw: GameWorld, ship: Vector2) -> Vector2:
	var pool: BulletPool = gw.bullets.pools[BulletField.Team.ENEMY]
	var best := Vector2.INF
	for i in pool.count:
		if ship.distance_to(pool.pos[i]) < ship.distance_to(best):
			best = pool.pos[i]
	return best


static func _toward(from: Vector2, to: Vector2) -> Vector2:
	var d := to - from
	if d.length() < 4.0:
		return Vector2.ZERO
	return d.normalized()


static func _align_y(ship: Vector2, target: Vector2) -> Vector2:
	var dy := target.y - ship.y
	return Vector2(0.0, clampf(dy / 40.0, -1.0, 1.0))
