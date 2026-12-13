extends GutTest
## TST-19: focused, headless coverage for component scripts whose own
## behaviour had no dedicated unit test. These assert CURRENT behaviour only;
## production code is untouched.

const CLASSIC: PowerBarDef = preload("res://data/power_bar/classic.tres")
const DEATH_RING: PatternDef = preload("res://data/patterns/scatterling_ring.tres")

var _made: Array[Entity] = []
var _drops: Array = []


func before_each() -> void:
	_made = []
	_drops = []


func after_each() -> void:
	for e in _made:
		if is_instance_valid(e):
			e.free()
	_made = []
	_drops = []


## Shared spawn_handler stub: records the request and returns a detached
## Entity carrying the requested def so strip-recursion can compare defs.
func _on_spawn(def: EnemyDef, at: Vector2, _mirror: bool) -> Entity:
	var child := Entity.new()
	child.def = def
	child.position = at
	_made.append(child)
	return child


func _on_pickup(id: StringName, at: Vector2) -> void:
	_drops.append([id, at])


func _entity_with(health_hp: float, at: Vector2) -> Entity:
	var e := Entity.new()
	e.position = at
	var h := Health.new()
	h.max_hp = health_hp
	e.add_child(h)
	return e


func _rules(effects: Dictionary = {}) -> RuleSet:
	var r := RuleSet.new()
	if not effects.is_empty():
		var u := UpgradeDef.new()
		u.effects = effects
		r.apply(u)
	return r


func test_coverage_file_loads_and_runs() -> void:
	assert_true(true)


# --- HatchGate -------------------------------------------------------------

func test_hatch_gate_defaults() -> void:
	assert_almost_eq(HatchGate.DEFAULT_CLOSED_TIME, 2.5, 0.001)
	assert_almost_eq(HatchGate.DEFAULT_OPEN_TIME, 1.5, 0.001)
	var gate := HatchGate.new()
	assert_false(gate.is_open, "a hatch starts closed")
	assert_almost_eq(gate.closed_time, HatchGate.DEFAULT_CLOSED_TIME, 0.001)
	assert_almost_eq(gate.open_time, HatchGate.DEFAULT_OPEN_TIME, 0.001)
	gate.free()


func test_hatch_gate_cycles_and_gates_the_emitter() -> void:
	var e := Entity.new()
	var emitter := Emitter.new()
	e.add_child(emitter)
	var gate := HatchGate.new()
	gate.closed_time = 0.1
	gate.open_time = 0.2
	e.add_child(gate)
	add_child_autofree(e)
	watch_signals(gate)

	assert_false(emitter.enabled, "a closed hatch keeps the emitter off")

	gate.tick(0.11, WorldContext.new())
	assert_true(gate.is_open)
	assert_true(emitter.enabled, "opening enables the sibling emitter")
	assert_signal_emitted(gate, "opened")

	gate.tick(0.21, WorldContext.new())
	assert_false(gate.is_open)
	assert_false(emitter.enabled, "closing disables it again")
	assert_signal_emitted(gate, "closed")
	assert_signal_emit_count(gate, "opened", 1)
	assert_signal_emit_count(gate, "closed", 1)


func test_hatch_gate_cycles_without_an_emitter() -> void:
	var e := Entity.new()
	var gate := HatchGate.new()
	gate.closed_time = 0.05
	gate.open_time = 0.05
	e.add_child(gate)
	add_child_autofree(e)
	watch_signals(gate)

	gate.tick(0.06, WorldContext.new())
	assert_true(gate.is_open, "a hatch with no emitter still opens")
	gate.tick(0.06, WorldContext.new())
	assert_false(gate.is_open)
	assert_signal_emit_count(gate, "opened", 1)
	assert_signal_emit_count(gate, "closed", 1)


# --- DeathBurst ------------------------------------------------------------

func test_death_burst_defaults_and_no_pattern_is_inert() -> void:
	var burst := DeathBurst.new()
	assert_null(burst.pattern)
	assert_eq(burst.team, BulletField.Team.ENEMY)
	assert_false(burst.done)
	burst.free()

	var combat := CombatSpace.new()
	var field := BulletField.new()
	field.setup(combat)
	var world := WorldContext.new()
	world.bullets = field

	var e := _entity_with(1.0, Vector2(500, 300))
	var inert := DeathBurst.new()
	e.add_child(inert)
	add_child_autofree(e)
	e.tick(1.0 / 60.0, world)
	watch_signals(inert)
	assert_true(e.health().damage(1.0))
	assert_false(inert.done, "no pattern means nothing fires")
	assert_signal_not_emitted(inert, "fired")
	assert_eq(field.count(), 0)

	field.dispose()
	field.free()
	combat.dispose()


func test_death_burst_fires_its_pattern_once_on_death() -> void:
	var combat := CombatSpace.new()
	var field := BulletField.new()
	field.setup(combat)
	var world := WorldContext.new()
	world.bullets = field

	var e := _entity_with(1.0, Vector2(640, 360))
	var burst := DeathBurst.new()
	burst.pattern = DEATH_RING
	e.add_child(burst)
	add_child_autofree(e)
	e.tick(1.0 / 60.0, world)
	watch_signals(burst)

	assert_eq(field.count(BulletField.Team.ENEMY), 0, "quiet before death")
	assert_true(e.health().damage(1.0))
	assert_true(burst.done, "the burst reports finished")
	assert_signal_emitted_with_parameters(burst, "fired", [DEATH_RING])
	assert_eq(field.count(BulletField.Team.ENEMY), DEATH_RING.bullets_at_rank(world.rank))

	e.health().damage(1.0)
	assert_eq(field.count(BulletField.Team.ENEMY), DEATH_RING.bullets_at_rank(world.rank),
		"the death volley never repeats")
	assert_signal_emit_count(burst, "fired", 1)

	field.dispose()
	field.free()
	combat.dispose()


# --- DeathSpawn ------------------------------------------------------------

func test_death_spawn_fans_children_on_death() -> void:
	var e := _entity_with(1.0, Vector2(500, 300))
	e.def = load("res://data/enemies/dart.tres")
	var split := DeathSpawn.new()
	split.child_def = e.def as EnemyDef
	split.count = 3
	split.spread = 20.0
	split.spawn_handler = _on_spawn
	e.add_child(split)
	add_child_autofree(e)
	e.tick(1.0 / 60.0, WorldContext.new())
	watch_signals(split)

	assert_true(split.child_def != null)
	assert_true(e.health().damage(1.0))
	assert_true(split.done)
	assert_signal_emit_count(split, "spawned", 3)
	assert_eq(_made.size(), 3)
	assert_almost_eq(_made[0].position.y, 280.0, 0.001)
	assert_almost_eq(_made[1].position.y, 300.0, 0.001)
	assert_almost_eq(_made[2].position.y, 320.0, 0.001)
	for child in _made:
		assert_almost_eq(child.position.x, 500.0, 0.001)

	e.health().damage(1.0)
	assert_signal_emit_count(split, "spawned", 3, "it never repeats")


func test_death_spawn_needs_a_def_and_a_positive_count() -> void:
	var zero := _entity_with(1.0, Vector2(100, 100))
	zero.def = load("res://data/enemies/dart.tres")
	var no_count := DeathSpawn.new()
	no_count.child_def = zero.def as EnemyDef
	no_count.count = 0
	no_count.spawn_handler = _on_spawn
	zero.add_child(no_count)
	add_child_autofree(zero)
	zero.tick(1.0 / 60.0, WorldContext.new())
	assert_true(zero.health().damage(1.0))
	assert_false(no_count.done, "a zero count spawns nothing")
	assert_eq(_made.size(), 0)

	var empty := _entity_with(1.0, Vector2(100, 100))
	var no_def := DeathSpawn.new()
	no_def.count = 4
	no_def.spawn_handler = _on_spawn
	empty.add_child(no_def)
	add_child_autofree(empty)
	empty.tick(1.0 / 60.0, WorldContext.new())
	assert_true(empty.health().damage(1.0))
	assert_false(no_def.done, "a missing child def spawns nothing")
	assert_eq(_made.size(), 0)


# --- DropOnDeath -----------------------------------------------------------

func test_drop_on_death_rolls_at_the_entity_position() -> void:
	var e := _entity_with(1.0, Vector2(700, 400))
	var table := DropTable.new()
	table.chance = 1.0
	var drop := DropOnDeath.new()
	drop.table = table
	e.add_child(drop)
	add_child_autofree(e)

	var world := WorldContext.new()
	world.pickup_handler = _on_pickup
	e.tick(1.0 / 60.0, world)
	assert_true(e.health().damage(1.0))
	assert_eq(_drops.size(), 1)
	assert_eq(_drops[0][0], &"capsule")
	assert_almost_eq((_drops[0][1] as Vector2).x, 700.0, 0.001)
	assert_almost_eq((_drops[0][1] as Vector2).y, 400.0, 0.001)


func test_drop_on_death_without_a_table_or_world_does_nothing() -> void:
	var e := _entity_with(1.0, Vector2(700, 400))
	var drop := DropOnDeath.new()
	e.add_child(drop)
	add_child_autofree(e)

	var world := WorldContext.new()
	world.pickup_handler = _on_pickup
	e.tick(1.0 / 60.0, world)
	assert_true(e.health().damage(1.0))
	assert_eq(_drops.size(), 0, "no table means no roll")

	var unticked := _entity_with(1.0, Vector2(700, 400))
	var table := DropTable.new()
	table.chance = 1.0
	var armed := DropOnDeath.new()
	armed.table = table
	unticked.add_child(armed)
	add_child_autofree(unticked)
	assert_true(unticked.health().damage(1.0))
	assert_eq(_drops.size(), 0, "without a ticked world there is nowhere to drop")


# --- Spawner ---------------------------------------------------------------

func test_spawner_configure_clamps_interval_and_count() -> void:
	var sp := Spawner.new()
	sp.configure(&"dart", 0.0, 0, 0)
	assert_almost_eq(sp.interval, Spawner.DEFAULT_INTERVAL, 0.001)
	assert_eq(sp.count, Spawner.MIN_COUNT)
	assert_eq(sp.max_alive, 0, "zero means no cap")
	sp.configure(&"dart", 0.001, 2, 5)
	assert_almost_eq(sp.interval, Spawner.MIN_INTERVAL, 0.001)
	assert_eq(sp.count, 5)
	sp.interval = 0.0
	assert_almost_eq(sp.interval, Spawner.MIN_INTERVAL, 0.001, "the setter clamps too")
	sp.free()


func test_spawner_release_uses_the_handler_and_respects_capacity() -> void:
	var e := _entity_with(5.0, Vector2(400, 300))
	var sp := Spawner.new()
	sp.configure(&"dart", 0.05, 1, 1)
	sp.spawn_handler = _on_spawn
	e.add_child(sp)
	add_child_autofree(e)
	watch_signals(sp)

	sp.release(WorldContext.new())
	assert_eq(sp.alive_count(), 1)
	assert_signal_emit_count(sp, "spawned", 1)
	assert_almost_eq(_made[0].position.x, 400.0 + Spawner.SPAWN_OFFSET.x, 0.001)
	assert_almost_eq(_made[0].position.y, 300.0 + Spawner.SPAWN_OFFSET.y, 0.001)

	sp.release(WorldContext.new())
	assert_eq(sp.alive_count(), 1, "max_alive blocks a second child")
	assert_signal_emit_count(sp, "spawned", 1)


func test_spawner_prunes_dead_children_and_stops_for_a_dead_owner() -> void:
	var e := _entity_with(5.0, Vector2(400, 300))
	var sp := Spawner.new()
	sp.configure(&"dart", 0.05, 0, 1)
	sp.spawn_handler = _on_spawn
	e.add_child(sp)
	add_child_autofree(e)
	watch_signals(sp)

	sp.release(WorldContext.new())
	assert_eq(sp.alive_count(), 1)
	_made[0].dead = true
	assert_eq(sp.alive_count(), 0, "a dead child is pruned")

	sp.release(WorldContext.new())
	assert_eq(sp.alive_count(), 1, "the spawner can release again")

	e.dead = true
	sp.release(WorldContext.new())
	assert_eq(sp.alive_count(), 1, "a dead owner spawns nothing")
	sp.tick(1.0, WorldContext.new())
	assert_signal_emit_count(sp, "spawned", 2, "and no tick picks it back up")


func test_spawner_tick_releases_on_its_cadence() -> void:
	var e := _entity_with(5.0, Vector2(400, 300))
	var sp := Spawner.new()
	sp.configure(&"dart", 0.05, 0, 1)
	sp.spawn_handler = _on_spawn
	e.add_child(sp)
	add_child_autofree(e)
	watch_signals(sp)

	var world := WorldContext.new()
	sp.tick(0.06, world)
	assert_eq(sp.alive_count(), 1)
	sp.tick(0.06, world)
	assert_eq(sp.alive_count(), 2)
	assert_signal_emit_count(sp, "spawned", 2)


# --- PowerUpReceiver -------------------------------------------------------

func test_power_up_receiver_setup_and_collect_announce_on_the_bus() -> void:
	var receiver := PowerUpReceiver.new()
	add_child_autofree(receiver)
	watch_signals(EventBus)
	receiver.setup(CLASSIC, _rules())

	assert_not_null(receiver.bar)
	assert_eq(receiver.bar.cursor, -1, "setup leaves nothing highlighted")
	assert_eq(receiver.bar.level(&"speed"), 0)
	var labels := receiver.labels()
	assert_eq(labels.size(), CLASSIC.slots.size())
	assert_eq(labels[CLASSIC.index_of(&"speed")], "SPEED")
	assert_signal_emitted(EventBus, "power_bar_changed", "setup announces the empty bar")

	receiver.collect()
	assert_eq(receiver.bar.cursor, 0, "a capsule advances the cursor")
	assert_signal_emit_count(EventBus, "power_bar_changed", 2)


func test_power_up_receiver_activate_buys_and_emits_power_activated() -> void:
	var body: Node2D = add_child_autofree(Node2D.new())
	body.position = Vector2(250, 360)
	var receiver := PowerUpReceiver.new()
	body.add_child(receiver)
	receiver.setup(CLASSIC, _rules())
	receiver.collect()
	watch_signals(EventBus)

	var slot := receiver.activate(body.global_position)
	assert_eq(slot, &"speed")
	assert_eq(receiver.bar.level(&"speed"), 1)
	assert_eq(receiver.bar.cursor, -1, "buying clears the highlight")
	assert_signal_emitted_with_parameters(EventBus, "power_activated",
		[&"speed", 1, body.global_position])


func test_power_up_receiver_overflow_emits_local_and_bus_signals() -> void:
	var body: Node2D = add_child_autofree(Node2D.new())
	body.position = Vector2(320, 200)
	var receiver := PowerUpReceiver.new()
	body.add_child(receiver)
	receiver.setup(CLASSIC, _rules({"capsule_overflow_score": 15}))
	for s: PowerSlotDef in CLASSIC.slots:
		receiver.bar.levels[s.id] = receiver.bar.max_level(s.id)
	watch_signals(receiver)
	watch_signals(EventBus)

	receiver.collect()
	assert_signal_emitted_with_parameters(receiver, "overflow_scored", [15])
	assert_signal_emitted_with_parameters(EventBus, "overflow_scored", [15, body.global_position])
