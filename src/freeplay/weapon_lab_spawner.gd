class_name WeaponLabSpawner
extends RefCounted
## Manual range population. The practice world owns simulation and death;
## both kinds of production child spawn pass through the same admission cap.

const MAX_ENEMIES := 12
const COLUMNS := [740.0, 946.0, 1152.0]
const ROWS := [360.0, 248.0, 472.0, 136.0, 584.0]

static var _definitions: Dictionary = {}
var _world: GameWorld
var _live: Array[Entity] = []
var _owns_range := false


## Held movers alone don't cover ground walkers or scripted charge / orbit.
## Pin the instance after behaviour runs, preserving its fire and death ticks.
class Anchor:
	extends Node
	var body: Entity
	var home: Vector2
	var sprite: SkinnedSprite
	var mover: Mover
	var hitbox: Hitbox

	func setup(entity: Entity) -> void:
		body = entity
		home = body.position
		sprite = body.get_component(SkinnedSprite) as SkinnedSprite
		mover = body.get_component(Mover) as Mover
		hitbox = body.get_component(Hitbox) as Hitbox
		if mover != null:
			mover.held = true
		if mover is GroundWalker:
			# Walkers ignore held and ground themselves before their emitter runs.
			(mover as GroundWalker).floor_y = home.y
			(mover as GroundWalker).walk_speed = 0.0
		body.add_child(self)
		body.refresh_components()

	func tick(_dt: float, _ctx: WorldContext) -> void:
		if mover != null:
			mover.held = true
		if sprite != null:
			sprite.position = Vector2.ZERO
		if body.position != home:
			body.position = home
			if hitbox != null:
				hitbox.sync()


static func _defs() -> Dictionary:
	if _definitions.is_empty():
		_definitions = ResourceDirectory.index_by_id(Spawner.ENEMY_DIR)
	return _definitions


static func catalog() -> Array[Dictionary]:
	var rows: Array[Dictionary] = []
	var defs := _defs()
	var ids := defs.keys()
	ids.sort_custom(func(a: StringName, b: StringName) -> bool: return String(a) < String(b))
	for id: StringName in ids:
		var def := defs[id] as EnemyDef
		if def != null:
			rows.append({"id": id, "display_name": def.display_name})
	return rows


func setup(world: GameWorld) -> void:
	clear()
	_world = world


func spawn(id: StringName, count: int, stationary: bool) -> int:
	if count not in [1, 3, 5] or not is_instance_valid(_world):
		return 0
	var def := _defs().get(id) as EnemyDef
	if def == null:
		return 0
	var spawned := 0
	_prune()
	for _i in count:
		if _live.size() >= MAX_ENEMIES:
			break
		var enemy := _create(def, _placement())
		if enemy == null:
			break
		if stationary:
			Anchor.new().setup(enemy)
		spawned += 1
	return spawned


func _placement() -> Vector2:
	# Refill holes rather than stacking on a survivor after a kill. The
	# world's normal spawn guard still protects the ship at close range.
	for x: float in COLUMNS:
		for y: float in ROWS:
			var at := Vector2(x, y)
			var free := true
			for other in _live:
				if other.position.distance_to(at) < SpawnSafety.SEPARATION:
					free = false
					break
			if free:
				return at
	return Vector2(COLUMNS.back(), ROWS.back())


func _create(def: EnemyDef, at: Vector2) -> Entity:
	var before := _world.ctx.enemies.size()
	_world.spawn_extra(def, at)
	if _world.ctx.enemies.size() <= before:
		return null
	var enemy: Entity = _world.ctx.enemies.back()
	# Remove any adaptive threat HP scaling on the instance, never the def.
	enemy.health().reset(def.hp)
	_live.append(enemy)
	_owns_range = true
	var split := enemy.get_component(DeathSpawn) as DeathSpawn
	if split != null:
		split.spawn_handler = _spawn_child.bind(enemy.get_instance_id())
	var carrier := enemy.get_component(Spawner) as Spawner
	if carrier != null:
		carrier.spawn_handler = _spawn_child.bind(enemy.get_instance_id())
	return enemy


func _spawn_child(def: EnemyDef, at: Vector2, _mirror: bool, parent_id: int) -> Entity:
	var source := instance_from_id(parent_id) as Entity
	_prune()
	if source == null or not _live.has(source):
		return null
	# DeathSpawn runs inside Health.died, just before GameWorld removes the
	# parent. Its slot is available immediately. Children fly as authored.
	var dying := int(source.health().is_dead)
	if _live.size() - dying >= MAX_ENEMIES:
		return null
	return _create(def, at)


func tick(_dt: float) -> void:
	_prune()


func live_count() -> int:
	_prune()
	return _live.size()


func _prune() -> void:
	if not is_instance_valid(_world):
		_live.clear()
		return
	for i in range(_live.size() - 1, -1, -1):
		var enemy := _live[i]
		if not is_instance_valid(enemy) or enemy.dead or not _world.ctx.enemies.has(enemy):
			_live.remove_at(i)


func clear() -> void:
	if _owns_range and is_instance_valid(_world):
		for enemy in _live:
			if is_instance_valid(enemy) and not enemy.dead:
				_world.ctx.enemies.erase(enemy)
				enemy.despawn()
		_world.bullets.clear(BulletField.Team.ENEMY)
	_live.clear()
	_owns_range = false
