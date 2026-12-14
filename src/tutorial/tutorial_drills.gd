class_name TutorialDrills
extends RefCounted
## Practice set-up and real success checks for each training lesson. `tick`
## returns the lesson's check event only once the real outcome happened: a
## drone killed by player shots, a parry counted by the combat kit, a bar
## level bought, a hit absorbed by the shield, words completed by the typing
## engine. Practice shots never cost a life: the ship is invulnerable except
## where a lesson needs the hit path, and there shots are culled before they
## can reach an unshielded ship.

const DART: EnemyDef = preload("res://data/enemies/dart.tres")
const ROUND: BulletDef = preload("res://data/bullets/enemy_round.tres")
const DRONE_POS := Vector2(860, 360)
const LOCK_DRONES: Array[Vector2] = [Vector2(600, 300), Vector2(600, 420)]
const SHOT_SPEED := 80.0
## Removed before a dash can carry the ship into the practice shot.
const CULL_RADIUS := 24.0
const MOVE_DISTANCE := 48.0
const PRACTICE_HP := 40.0
const WALL_SHOTS := 12
const WALL_RADIUS := 300.0
const WALL_SPEED := 40.0

var world: GameWorld
var run: RunState
var registry: UpgradeRegistry
var swap := TutorialSwap.new()
var bar := TutorialBarDrills.new()
## Sub-step inside a lesson (collect then buy, buy then hold, swap then finish).
var phase := 0
var words := 0
var id := ""
var _drones: Array[Entity] = []
var _homes: Array[Vector2] = []
var _origin := Vector2.ZERO
var _base := 0
var _was_dashing := false
var _saw_q := false
var _saw_e := false


func setup(p_world: GameWorld, p_run: RunState, p_registry: UpgradeRegistry, layout: PowerBarDef) -> void:
	world = p_world
	run = p_run
	registry = p_registry
	bar.setup(self, layout)


func arm(lesson: String) -> void:
	clear()
	id = lesson
	phase = 0
	words = 0
	_saw_q = false
	_saw_e = false
	_origin = world.player.position if world.player != null else Vector2.ZERO
	var kit := world.feel.kit if world.feel != null else null
	match lesson:
		"move", "dash", "charge":
			spawn_drone(DRONE_POS, false)
		"shoot":
			spawn_drone(DRONE_POS, true)
		"lock_on":
			for at in LOCK_DRONES:
				spawn_drone(at, false)
		"swap":
			spawn_drone(DRONE_POS, false)
			swap.arm(world, run, registry)
		"bomb":
			_spawn_wall()
		"mod", "fusion", "essence", "weave", "shield":
			bar.arm(lesson)
		"type":
			EventBus.typing_word_completed.connect(_on_word)
			_begin_typing()
	if kit != null:
		match lesson:
			"parry":
				_base = int(kit.parry.stats().get("parries", 0))
			"charge":
				_base = kit.charge_shots
			"lock_on":
				_base = kit.lock_shots
	_was_dashing = world.controller.dash_time > 0.0


## The check event once the lesson's real outcome happened, else "".
func tick(_dt: float) -> String:
	_guard()
	var kit := world.feel.kit if world.feel != null else null
	match id:
		"move":
			if world.player.position.distance_to(_origin) >= MOVE_DISTANCE:
				return "moved"
		"shoot":
			if alive_drones() == 0:
				return "target_down"
		"dash":
			keep_drones()
			var dashing := world.controller.dash_time > 0.0
			var started := dashing and not _was_dashing
			_was_dashing = dashing
			if started:
				return "dashed"
		"parry":
			return _tick_parry()
		"charge":
			keep_drones()
			if kit != null and kit.charge_shots > _base:
				return "charged"
		"lock_on":
			keep_drones()
			if kit != null and kit.lock_shots > _base:
				return "locked"
		"bomb":
			if kit != null and kit.bombs.is_active(world.ctx.time):
				return "bombed"
			if world.bullets.pools[BulletField.Team.ENEMY].count == 0:
				_spawn_wall()
		"swap":
			return _tick_swap()
		"mod", "fusion", "essence", "weave", "shield":
			return bar.tick()
		"type":
			return _tick_type()
		"stage":
			if _saw_q and _saw_e:
				return "stage_tabs"
	return ""


func on_tab(direction: int) -> void:
	if direction < 0:
		_saw_q = true
	elif _saw_q:
		_saw_e = true


func on_swap_pressed() -> void:
	if id == "swap":
		swap.press()


func clear() -> void:
	for drone in _drones:
		if drone != null and is_instance_valid(drone) and not drone.dead:
			if world != null and world.ctx != null:
				world.ctx.enemies.erase(drone)
			drone.despawn()
	_drones.clear()
	_homes.clear()
	if world != null and world.bullets != null:
		world.bullets.clear(BulletField.Team.ENEMY)
	if world != null and world.pickups != null:
		world.pickups.clear()
	if id == "swap":
		swap.disarm()
	bar.clear()
	if id == "type" and world != null and world.typing != null:
		world.typing.end_practice()
	if EventBus.typing_word_completed.is_connected(_on_word):
		EventBus.typing_word_completed.disconnect(_on_word)
	id = ""


func _tick_parry() -> String:
	var kit := world.feel.kit if world.feel != null else null
	if kit != null and int(kit.parry.stats().get("parries", 0)) > _base:
		world.bullets.clear(BulletField.Team.ENEMY)
		return "parried"
	cull_shots(CULL_RADIUS)
	if world.bullets.pools[BulletField.Team.ENEMY].count == 0:
		var origin := world.player.position
		world.bullets.spawn(ROUND, Vector2(origin.x + 36.0, origin.y - 150.0), Vector2.ZERO, BulletField.Team.ENEMY)
	return ""


func _tick_swap() -> String:
	if phase == 0:
		keep_drones()
		if swap.swapped:
			phase = 1
			keep_drones()
		return ""
	if alive_drones() == 0:
		return "swapped"
	return ""


func _tick_type() -> String:
	if words >= TutorialCatalog.TYPE_WORDS:
		world.typing.end_practice()
		return "typed"
	if world.typing != null and not world.typing.is_active():
		_begin_typing()
	return ""


func _begin_typing() -> void:
	if world.typing != null:
		world.typing.begin_practice(TrainingSession.typing_segment())


## Invulnerable except where the lesson needs the real hit path: parry only
## resolves on a vulnerable ship, and the shield needs a real hit to absorb.
func _guard() -> void:
	var health := world.controller.health
	if health == null:
		return
	var open := id == "parry" or (id == "shield" and bar.phase == 1 and world.controller.shield_hp > 0)
	health.invulnerable_time = 0.0 if open else 1.0


## Drops enemy shots within `radius` of the ship (none when negative) and any
## that left the play field.
func cull_shots(radius: float) -> void:
	var pool: BulletPool = world.bullets.pools[BulletField.Team.ENEMY]
	var origin := world.player.position
	var i := pool.count - 1
	while i >= 0:
		var p := pool.pos[i]
		if (radius > 0.0 and p.distance_to(origin) < radius) or p.x < 20.0 or p.y < -20.0 or p.y > world.ctx.bounds.end.y + 20.0:
			pool.remove(i)
		i -= 1


func _spawn_wall() -> void:
	var centre := world.player.position
	for i in WALL_SHOTS:
		var angle := -PI * 0.45 + PI * 0.9 * float(i) / float(WALL_SHOTS - 1)
		var at := centre + Vector2.from_angle(angle) * WALL_RADIUS
		world.bullets.spawn(ROUND, at, (centre - at).normalized() * WALL_SPEED, BulletField.Team.ENEMY)


func spawn_drone(at: Vector2, fragile: bool) -> void:
	world.spawn_extra(DART, at)
	if world.ctx.enemies.is_empty():
		return
	var drone := world.ctx.enemies[world.ctx.enemies.size() - 1] as Entity
	if drone == null:
		return
	drone.position = at
	drone.set_meta(&"tutorial_drone", true)
	var mover := drone.get_component(Mover) as Mover
	if mover != null:
		mover.held = true
	var hitbox := drone.get_component(Hitbox) as Hitbox
	if hitbox != null:
		hitbox.contact_damage = false
	var health := drone.health()
	if health != null and not fragile:
		health.max_hp = PRACTICE_HP
		health.hp = PRACTICE_HP
	_drones.append(drone)
	_homes.append(at)


## Respawns practice targets the auto-fire already destroyed.
func keep_drones() -> void:
	var homes: Array[Vector2] = []
	var keep: Array[Entity] = []
	for i in _drones.size():
		var drone := _drones[i]
		if drone != null and is_instance_valid(drone) and not drone.dead:
			keep.append(drone)
		else:
			homes.append(_homes[i])
	if homes.is_empty():
		return
	var kept_homes: Array[Vector2] = []
	for drone in keep:
		kept_homes.append(_homes[_drones.find(drone)])
	_drones = keep
	_homes = kept_homes
	for at in homes:
		spawn_drone(at, false)


func alive_drones() -> int:
	var n := 0
	for drone in _drones:
		if drone != null and is_instance_valid(drone) and not drone.dead:
			n += 1
	return n


func first_drone() -> Vector2:
	for drone in _drones:
		if drone != null and is_instance_valid(drone) and not drone.dead:
			return drone.position
	return Vector2.INF


func nearest_shot() -> Vector2:
	var pool: BulletPool = world.bullets.pools[BulletField.Team.ENEMY]
	var origin := world.player.position
	var best := Vector2.INF
	for i in pool.count:
		if origin.distance_squared_to(pool.pos[i]) < origin.distance_squared_to(best):
			best = pool.pos[i]
	return best


func nearest_pickup() -> Vector2:
	var origin := world.player.position
	var best := Vector2.INF
	for node in world.pickups.live:
		if is_instance_valid(node) and origin.distance_squared_to(node.position) < origin.distance_squared_to(best):
			best = node.position
	return best


func saw_q() -> bool:
	return _saw_q


func _on_word(_target: int, _word: String, _chips: int, _at: Vector2) -> void:
	if id == "type":
		words += 1
