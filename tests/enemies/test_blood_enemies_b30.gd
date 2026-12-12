extends GutTest
## ENM-19: two data-only blood-level enemies. The Marrow Turret is a scrolling
## ground/ceiling turret that fires fast three-way bone shards, and the Plasma
## Cell is tiny, fragile fodder that arrives in big weaving groups. Neither is
## wired into a stage here; the .tres files drive every value.

const MARROW: EnemyDef = preload("res://data/enemies/marrow_turret.tres")
const PLASMA: EnemyDef = preload("res://data/enemies/plasma_cell.tres")
const SHARDS: PatternDef = preload("res://data/patterns/marrow_shards.tres")
const DART: EnemyDef = preload("res://data/enemies/dart.tres")
const SWARMLING: EnemyDef = preload("res://data/enemies/swarmling.tres")
const DT := 1.0 / 60.0

var _combat: CombatSpace
var _field: BulletField
var _world: WorldContext


func before_each() -> void:
	_combat = CombatSpace.new()
	_field = BulletField.new()
	_field.setup(_combat)
	_world = WorldContext.new()
	_world.bullets = _field
	_world.player_pos = Vector2(200, 360)


func after_each() -> void:
	_field.dispose()
	_field.free()
	_combat.dispose()


func _marrow(at: Vector2 = Vector2(1000, 300)) -> Entity:
	var e := EnemyFactory.build(MARROW, at)
	add_child_autofree(e)
	return e


func _plasma(at: Vector2 = Vector2(1100, 300)) -> Entity:
	var e := EnemyFactory.build(PLASMA, at)
	add_child_autofree(e)
	return e


func test_b30_blood_enemies_load_and_build() -> void:
	assert_eq(MARROW.id, &"marrow_turret")
	assert_eq(MARROW.display_name, "Marrow Turret")
	assert_false(MARROW.sprite_key.is_empty(), "the marrow turret names a sprite key")
	assert_almost_eq(MARROW.hp, DART.hp * 3.0, 0.001, "about three darts' worth of hp")
	assert_eq(MARROW.move.kind, MoveDef.Kind.SCROLL, "a ground/ceiling turret rides the scroll")
	assert_eq(MARROW.patterns.size(), 1, "the marrow turret carries one pattern")
	assert_eq(MARROW.patterns[0].id, SHARDS.id, "it fires the marrow shards")
	assert_almost_eq(MARROW.fire_interval, 1.6, 0.001, "a volley about every 1.6 s")

	var turret := _marrow()
	assert_eq(turret.def, MARROW)
	assert_eq(turret.entity_id, &"marrow_turret")
	assert_eq(turret.team, Entity.Team.ENEMY)
	assert_eq(turret.points, MARROW.points)
	var turret_health := turret.get_component(Health) as Health
	assert_not_null(turret_health, "the marrow turret has health")
	assert_almost_eq(turret_health.max_hp, MARROW.hp, 0.001)
	var turret_hitbox := turret.get_component(Hitbox) as Hitbox
	assert_not_null(turret_hitbox, "the marrow turret has a hitbox")
	assert_almost_eq(turret_hitbox.radius, MARROW.hitbox_radius, 0.001)
	assert_not_null(turret.get_component(Mover), "the marrow turret moves")
	assert_not_null(turret.get_component(Emitter), "the marrow turret fires")

	assert_eq(PLASMA.id, &"plasma_cell")
	assert_eq(PLASMA.display_name, "Plasma Cell")
	assert_false(PLASMA.sprite_key.is_empty(), "the plasma cell names a sprite key")
	assert_lt(PLASMA.hp, DART.hp, "weaker than a dart")
	assert_true(PLASMA.patterns.is_empty(), "the plasma cell carries no bullets")
	assert_eq(PLASMA.move.kind, MoveDef.Kind.SINE, "it weaves")
	assert_gt(absf(PLASMA.move.velocity.x), absf(SWARMLING.move.velocity.x),
		"faster fodder than a swarmling")

	var cell := _plasma()
	assert_eq(cell.def, PLASMA)
	assert_eq(cell.entity_id, &"plasma_cell")
	assert_eq(cell.team, Entity.Team.ENEMY)
	assert_eq(cell.points, PLASMA.points)
	var cell_health := cell.get_component(Health) as Health
	assert_not_null(cell_health, "the plasma cell has health")
	assert_almost_eq(cell_health.max_hp, PLASMA.hp, 0.001)
	var cell_hitbox := cell.get_component(Hitbox) as Hitbox
	assert_not_null(cell_hitbox, "the plasma cell has a hitbox")
	assert_almost_eq(cell_hitbox.radius, PLASMA.hitbox_radius, 0.001)
	assert_not_null(cell.get_component(Mover), "the plasma cell moves")
	assert_null(cell.get_component(Emitter), "a bulletless plasma cell has no emitter")


func test_marrow_turret_fires_bone_shards() -> void:
	assert_eq(SHARDS.id, &"marrow_shards")
	assert_eq(SHARDS.shape, PatternDef.Shape.FAN, "the volley is a spread")
	assert_eq(SHARDS.count, 3, "three bone shards per volley")
	assert_almost_eq(SHARDS.spread_deg, 26.0, 0.001)
	assert_not_null(SHARDS.bullet, "the spread names its bullet")
	assert_gt(SHARDS.speed, 300.0, "fast bone shards")
	assert_true(SHARDS.aimed, "the spread aims at the player")

	var e := _marrow(Vector2(1000, 300))
	var emitter := e.get_component(Emitter) as Emitter
	assert_not_null(emitter, "the marrow turret has an Emitter")
	assert_almost_eq(emitter.interval, MARROW.fire_interval, 0.001)
	assert_almost_eq(emitter.telegraph, MARROW.telegraph, 0.001)

	var clock := [0.0]
	var marks := []
	emitter.fired.connect(func(_p: PatternDef) -> void: marks.append(clock[0]))
	var spawned_before := _field.spawned_total
	var max_ticks := int(ceil((MARROW.fire_delay + 0.5) / DT))
	for i in max_ticks:
		e.tick(DT, _world)
		clock[0] += DT
		if emitter.shots_fired > 0:
			break

	assert_eq(emitter.shots_fired, 1, "the marrow turret fires after its delay")
	assert_eq(_field.spawned_total - spawned_before, SHARDS.count,
		"the first volley is a three-way spread")
	assert_eq(marks.size(), 1, "the shot follows the telegraph")

	var pool := _field.pools[BulletField.Team.ENEMY]
	var angles: Array[float] = []
	for i in SHARDS.count:
		assert_almost_eq(pool.vel[i].length(), SHARDS.speed, 0.001,
			"shard %d keeps its speed" % i)
		angles.append(fposmod(rad_to_deg(pool.vel[i].angle()), 360.0))
	angles.sort()
	assert_almost_eq(fposmod(angles[2] - angles[0], 360.0), SHARDS.spread_deg, 0.5,
		"the outer shards bracket the full spread")
	var to_player := (_world.player_pos - e.global_position).normalized()
	assert_gt(pool.vel[1].normalized().dot(to_player), 0.999, "the middle shard aims at the player")

	var first_fire: float = clock[0]
	spawned_before = _field.spawned_total
	for i in int(ceil((MARROW.fire_interval + 0.5) / DT)):
		e.tick(DT, _world)
		clock[0] += DT
		if emitter.shots_fired > 1:
			break
	assert_eq(emitter.shots_fired, 2, "the marrow turret fires a second volley")
	assert_eq(_field.spawned_total - spawned_before, SHARDS.count,
		"the second volley is another three-way spread")
	assert_almost_eq(clock[0] - first_fire, MARROW.fire_interval, 0.1,
		"volleys are about 1.6 s apart")


func test_plasma_cells_come_in_fast_groups() -> void:
	assert_gt(PLASMA.move.amplitude, SWARMLING.move.amplitude, "wider waves than a swarmling")
	assert_gt(PLASMA.move.frequency, SWARMLING.move.frequency, "a quicker weave")
	assert_gt(absf(PLASMA.move.velocity.x), absf(DART.move.velocity.x), "faster than a dart")
	assert_lt(PLASMA.size.x, DART.size.x, "a tiny body")

	var group: Array[Entity] = []
	var start_y: Array[float] = []
	for i in 5:
		var y := 200.0 + 40.0 * i
		var e := _plasma(Vector2(1200, y))
		group.append(e)
		start_y.append(y)

	var start_x := group[0].position.x
	var min_y := group[0].position.y
	var max_y := min_y
	for i in 180:
		for e in group:
			e.tick(DT, _world)
		min_y = minf(min_y, group[0].position.y)
		max_y = maxf(max_y, group[0].position.y)

	for e in group:
		assert_almost_eq(e.position.x, start_x + PLASMA.move.velocity.x * 180.0 * DT, 0.5,
			"every plasma cell flies left at the data speed")
	var offset := group[0].position.y - start_y[0]
	for i in group.size():
		assert_almost_eq(group[i].position.y - start_y[i], offset, 0.5,
			"the cells weave together as one group")
	assert_almost_eq(max_y - min_y, 2.0 * PLASMA.move.amplitude, 1.5,
		"the group sweeps the full sine wave")
