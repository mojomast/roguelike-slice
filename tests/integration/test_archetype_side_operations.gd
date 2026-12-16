extends GutTest
## Production side authorities, with no artificial score/capsule rewards.

var world: GameWorld
var space: HorizontalArchetypeSpace


class Pilot extends RefCounted:
	func read(_world: WorldContext, _can_buy: bool) -> PlayerIntent:
		return PlayerIntent.new()


func before_each() -> void:
	world = GameWorld.new()
	add_child(world)
	world.setup_run(preload("res://data/power_bar/classic.tres"), RuleSet.new(), 3, Pilot.new())
	world.set_physics_process(false)
	space = world.controller.weapons.horizontal_archetype


func after_each() -> void:
	world.free()


func _enemy(at: Vector2, hp: float = 30.0) -> Hitbox:
	var def := EnemyDef.new()
	def.id = &"authority_target"
	def.hp = hp
	def.hitbox_radius = 8.0
	def.move = MoveDef.new()
	def.move.kind = MoveDef.Kind.LINEAR
	def.move.velocity = Vector2.ZERO
	var entity := EnemyFactory.build(def, at)
	world._add_entity(entity)
	return entity.get_component(Hitbox) as Hitbox


func _shot(at: Vector2, interaction: int = ProjectileClass.Kind.REFLECTABLE) -> int:
	var def := preload("res://data/bullets/enemy_round.tres").duplicate() as BulletDef
	def.interaction = interaction
	assert_true(world.bullets.spawn(def, at, Vector2.LEFT * 10.0, BulletField.Team.ENEMY))
	var pool := world.bullets.pools[BulletField.Team.ENEMY]
	return pool.serial[pool.count - 1]


func test_capture_hold_release_and_intercept_resolve_stable_serials_after_compaction() -> void:
	var first := _shot(Vector2(300, 200))
	var captured := _shot(Vector2(400, 200))
	var immune := _shot(Vector2(500, 200), ProjectileClass.Kind.UNREFLECTABLE)
	assert_true(space.remove_projectile(first, &"intercept"))
	assert_false(space.remove_projectile(first, &"intercept"))
	assert_false(space.remove_projectile(immune, &"intercept"))
	assert_false(space.capture_projectile(immune, {}))
	assert_true(space.capture_projectile(captured, {}))
	assert_false(space.capture_projectile(captured, {}))
	assert_eq(world.bullets.count(BulletField.Team.ENEMY), 1)
	assert_true(space.hold_projectile(captured, Vector2(200, 100)))
	assert_true(space.release_projectile(captured, Vector2(200, 100), Vector2.RIGHT * 200, 4.0, {}))
	assert_false(space.release_projectile(captured, Vector2.ZERO, Vector2.ZERO, 4.0, {}))
	assert_eq(world.bullets.count(BulletField.Team.PLAYER), 1)
	var pool := world.bullets.pools[BulletField.Team.PLAYER]
	assert_eq(pool.pos[0], Vector2(200, 100))
	assert_eq(pool.vel[0], Vector2.RIGHT * 200)
	assert_eq(pool.damage_override[0], 4.0)
	assert_eq(world.score.score, 0)
	assert_eq(world.stats.capsules, 0)


func test_impulses_mutate_real_mover_and_compatible_projectile_without_shared_def_edits() -> void:
	var hitbox := _enemy(Vector2(400, 300))
	var mover := hitbox.entity().get_component(Mover) as Mover
	var original := mover.move.velocity
	assert_true(space.apply_target_impulse(hitbox.get_instance_id(), Vector2.LEFT * 90.0))
	mover.tick(GameWorld.DT, world.ctx)
	assert_lt(hitbox.global_position.x, 400.0)
	assert_eq(mover.move.velocity, original)
	mover.held = true
	assert_false(space.apply_target_impulse(hitbox.get_instance_id(), Vector2.RIGHT))
	var id := _shot(Vector2(100, 100))
	assert_true(space.nudge_projectile(id, Vector2.DOWN * 50))
	world.bullets.step(GameWorld.DT)
	var pool := world.bullets.pools[BulletField.Team.ENEMY]
	assert_gt(pool.pos[0].y, 100.0)
	assert_eq(pool.vel[0].y, 50.0)
	var immune := _shot(Vector2(200, 100), ProjectileClass.Kind.UNREFLECTABLE)
	assert_false(space.nudge_projectile(immune, Vector2.DOWN * 50))


func test_region_damage_uses_weakpoint_armor_and_effective_damage_once_per_entity() -> void:
	var target := _enemy(Vector2(300, 300), 10.0)
	target.damage_mult = 2.0
	var armor := _enemy(Vector2(320, 300))
	armor.armored = true
	var outside := _enemy(Vector2(600, 500))
	var extra := Hitbox.new()
	extra.radius = 8.0
	target.entity().add_child(extra)
	extra.attach(world.combat)
	var event := EffectEvent.new()
	event.archetype_id = &"phase_guillotine"
	event.effect_id = &"plane"
	event.damage = 8.0
	event.payload = {"start": [200.0, 300.0], "end": [400.0, 300.0], "width": 12.0}
	var results := space.apply_region_damage(event, &"segment")
	assert_eq(results.size(), 1)
	assert_true(results[0]["accepted"])
	assert_eq(results[0]["damage"], 10.0)
	assert_eq(results[0]["overkill"], 6.0)
	assert_eq(world.stats.kills, 1)
	assert_eq(armor.health().hp, 30.0)
	assert_eq(outside.health().hp, 30.0)
	assert_eq(event.target_id, 0, "one target's result cannot mutate the region root")


func test_heal_clamps_living_health_and_never_rewards_or_resurrects() -> void:
	var health := world.controller.health
	health.max_hp = 3.0
	health.hp = 1.0
	var event := EffectEvent.new()
	event.payload = {"heal": 10.0}
	var result := space.heal_player(event)
	assert_true(result["accepted"])
	assert_eq(result["restored"], 2.0)
	assert_eq(health.hp, 3.0)
	assert_eq(world.score.score, 0)
	assert_eq(world.lives, 3)
	health.is_dead = true
	health.hp = 0.0
	assert_false(space.heal_player(event)["accepted"])
	assert_eq(health.hp, 0.0)


func test_graze_facts_come_from_real_marking_once_and_direct_hits_are_excluded() -> void:
	world.controller.health.invulnerable_time = 0.0
	var at := world.player.global_position
	var id := _shot(at + Vector2(15, 0))
	world._resolve_player_hits()
	var facts := space.take_graze_facts()
	assert_eq(facts.size(), 1)
	assert_eq(facts[0]["id"], id)
	assert_gt(float(facts[0]["gap"]), 0.0)
	world._resolve_player_hits()
	assert_true(space.take_graze_facts().is_empty())
	_shot(at)
	world._resolve_player_hits()
	assert_true(space.take_graze_facts().is_empty())


func test_context_reset_does_not_join_a_movement_segment_across_transition() -> void:
	var first := space.context_facts()
	assert_eq(first["previous_position"], space.origin())
	world.player.position += Vector2(30, 20)
	var moved := space.context_facts()
	assert_eq(moved["previous_position"], space.origin() - Vector2(30, 20))
	world.player.position += Vector2(500, 0)
	space.reset_context()
	var returned := space.context_facts()
	assert_eq(returned["previous_position"], space.origin())
	assert_eq(returned["player_radius"], world.controller.hitbox.radius)


func test_direct_damage_refuses_player_but_accepts_boss_part_owned_by_world() -> void:
	var event := EffectEvent.new()
	event.archetype_id = &"solar_lance"
	event.effect_id = &"beam"
	event.damage = 3.0
	event.target_id = world.controller.hitbox.get_instance_id()
	var before := world.controller.health.hp
	assert_false(space.apply_damage(event)["accepted"])
	assert_eq(world.controller.health.hp, before)
	var hull := _enemy(Vector2(500, 300)).entity()
	var part := BossPart.new()
	hull.add_child(part)
	var hitbox := BossPart.PartHitbox.new()
	hull.add_child(hitbox)
	var definition := BossPartDef.new()
	definition.id = &"authority_part"
	definition.hp = 10.0
	part.setup(definition, hitbox)
	hitbox.attach(world.combat)
	event.target_id = hitbox.get_instance_id()
	assert_true(space.apply_damage(event)["accepted"])
	assert_eq(part.health().hp, 7.0)
	assert_eq(hull.health().hp, 30.0)
	var found := false
	for row in space.targets():
		if int(row["id"]) == hitbox.get_instance_id():
			found = true
			assert_eq(row["hp"], 7.0, "target facts use part health, not hull health")
	assert_true(found)


func _install_unadmitted(id: StringName, evolutions: Array[StringName] = []) -> ArchetypeExecutor:
	# P1 verifies actual behaviour/adapter execution before P2 permits public
	# acquisition. Only the build installation gate is replaced by this fixture.
	var rack := WeaponRack.new()
	var build := rack.current()
	build.archetype_id = id
	build.evolution_ids = evolutions
	var system := world.controller.weapons
	system.rack = rack
	var executor := system.archetype_executor
	executor.bind_rack(rack, 7)
	executor.bind_space(space)
	var definition := ArchetypeLibrary.load_dir().get_def(id)
	if definition == null:
		definition = load("res://data/archetypes_pending/%s.tres" % id) as ArchetypeDef
	var behaviour := ArchetypeRuntimeCatalog.instantiate(definition)
	ArchetypeRuntimeCatalog.configure_evolutions(behaviour, definition, evolutions)
	executor._behaviours[0] = behaviour
	return executor


func test_graviton_real_requests_pull_targets_then_collapse_without_aggregate_double_damage() -> void:
	var executor := _install_unadmitted(&"graviton_well")
	var target := _enemy(space.origin() + Vector2(90, 0))
	var start := target.global_position
	executor.begin_tick(GameWorld.DT, 0)
	executor.fire_main()
	executor.end_tick()
	assert_eq(executor.budget.secondary_count, 1)
	assert_eq(space._view.records.size(), 1)
	for i in 74:
		executor.begin_tick(GameWorld.DT, 0)
		executor.end_tick()
		(target.entity().get_component(Mover) as Mover).tick(GameWorld.DT, world.ctx)
	assert_lt(target.global_position.x, start.x)
	assert_eq(target.health().hp, 27.0)
	assert_eq(executor.budget.secondary_count, 0)
	assert_eq(executor.route_refusals, 0)
	assert_true(space._view.records.is_empty())


func test_graviton_capture_release_uses_real_pool_and_original_cause_after_swap() -> void:
	var executor := _install_unadmitted(&"graviton_well", [&"perihelion_engine"])
	var id := _shot(space.origin() + Vector2(50, 0))
	executor.begin_tick(GameWorld.DT, 0)
	executor.fire_main()
	executor.end_tick()
	executor.begin_tick(GameWorld.DT, 0)
	executor.end_tick()
	assert_eq(world.bullets.count(BulletField.Team.ENEMY), 0)
	assert_true(space.operations.held.has(id))
	assert_eq(executor.budget.secondary_count, 2)
	for i in 49:
		executor.begin_tick(GameWorld.DT, 0)
		executor.end_tick()
	assert_false(space.operations.held.has(id))
	var pool := world.bullets.pools[BulletField.Team.PLAYER]
	assert_eq(pool.count, 1)
	var cause := pool.causes[0] as Dictionary
	assert_eq(cause["slot"], 0)
	assert_eq((cause["event"] as EffectEvent).damage, 1.5)
	# Parking must retain already-released projectiles, with the launch owner.
	executor.park_active(&"swap")
	executor.rack.active = 1
	executor.begin_tick(GameWorld.DT, 1)
	assert_eq(pool.count, 1)
	var target := _enemy(pool.pos[0])
	world._resolve_player_shots()
	assert_eq(target.health().hp, 28.5)
	assert_eq(executor.budget.secondary_count, 0)
	assert_eq(executor.route_refusals, 0)
	assert_eq(world.stats.cancels, 0)
	assert_eq(world.stats.capsules, 0)


func test_capture_refusal_rolls_back_orbit_and_park_retires_real_held_projectile() -> void:
	var executor := _install_unadmitted(&"graviton_well", [&"perihelion_engine"])
	executor.begin_tick(GameWorld.DT, 0)
	executor.fire_main()
	executor.end_tick()
	var id := _shot(space.origin() + Vector2(40, 0))
	executor.begin_tick(GameWorld.DT, 0)
	assert_true(space.remove_projectile(id, &"intercept"))
	executor.end_tick()
	var behaviour := executor.behaviour_for(0) as GravitonWellBehaviour
	assert_eq(behaviour.counters()["orbit_captures"], 0)
	assert_eq(executor.budget.secondary_count, 1)
	id = _shot(space.origin() + Vector2(40, 0))
	executor.begin_tick(GameWorld.DT, 0)
	executor.end_tick()
	assert_true(space.operations.held.has(id))
	executor.park_active(&"tunnel")
	assert_true(space.operations.held.is_empty())
	assert_true(space._view.records.is_empty())
	assert_eq(executor.budget.secondary_count, 0)
	assert_eq(behaviour.counters()["active_wells"], 0)
	assert_eq(world.bullets.count(BulletField.Team.PLAYER), 0)


func test_chrono_echo_release_has_real_damage_and_accepted_kill_feedback_without_recursion() -> void:
	var executor := _install_unadmitted(&"chrono_fracture", [&"last_tuesday_paradox"])
	var target := _enemy(space.origin() + Vector2(30, 0), 1.0)
	executor.begin_tick(GameWorld.DT, 0)
	executor.set_fire_damage(4.0)
	executor.note_charge_stage(2)
	executor.release_charge({"stage": 2})
	executor.end_tick()
	var behaviour := executor.behaviour_for(0) as ChronoFractureBehaviour
	assert_eq(behaviour.counters()["recorded_total"], 1)
	for i in 24:
		executor.begin_tick(GameWorld.DT, 0)
		executor.end_tick()
	var pool := world.bullets.pools[BulletField.Team.PLAYER]
	assert_eq(pool.count, 1)
	var cause := pool.causes[0] as Dictionary
	var event := cause["event"] as EffectEvent
	assert_eq(event.generation, 1)
	assert_eq(event.payload["charge_stage"], 2)
	assert_almost_eq(event.damage, 1.8, 0.00001)
	assert_gt(target.global_position.x, pool.pos[0].x)
	for i in 4:
		world.bullets.step(GameWorld.DT)
		world._resolve_player_shots()
	executor.end_tick()
	assert_eq(world.stats.kills, 1)
	assert_eq(behaviour.counters()["echo_kills_total"], 1)
	assert_eq(behaviour.counters()["recorded_total"], 1)
	assert_eq(executor.budget.secondary_count, 0)
	assert_eq(executor.route_refusals, 0)


func test_cancel_clears_accumulated_energy_without_firing_or_destroying_established_well() -> void:
	var executor := _install_unadmitted(&"graviton_well")
	executor.begin_tick(GameWorld.DT, 0)
	executor.fire_main()
	executor.end_tick()
	executor.note_charge_stage(3)
	executor.cancel_charge(&"pause")
	executor.end_tick()
	var behaviour := executor.behaviour_for(0) as GravitonWellBehaviour
	assert_eq(behaviour.counters()["charge_energy"], 0)
	assert_eq(behaviour.counters()["active_wells"], 1)
	executor = _install_unadmitted(&"singularity_driver")
	executor.begin_tick(GameWorld.DT, 0)
	executor.note_charge_stage(3)
	executor.cancel_charge(&"pause")
	executor.fire_main()
	executor.end_tick()
	assert_eq(executor.budget.history().size(), 0)


func test_storm_discharge_consumes_real_graze_facts_once_without_recounting_live_shots() -> void:
	var executor := _install_unadmitted(&"storm_harvester")
	var target := _enemy(space.origin() + Vector2(200, 0), 100.0)
	var at := world.player.global_position
	world.controller.health.invulnerable_time = 0.0
	for offset in [Vector2(15, 0), Vector2(0, 15), Vector2(0, -15)]:
		_shot(at + offset)
	world._resolve_player_hits()
	executor.begin_tick(GameWorld.DT, 0)
	executor.end_tick()
	assert_eq(target.health().hp, 76.0)
	assert_eq(world.bullets.count(BulletField.Team.ENEMY), 3)
	for i in 5:
		world._resolve_player_hits()
		executor.begin_tick(GameWorld.DT, 0)
		executor.end_tick()
	assert_eq(target.health().hp, 76.0, "the live rows are not a second graze source")
	assert_eq(executor.route_refusals, 0)


func test_phase_telegraph_uses_live_movement_and_retires_at_transition() -> void:
	var executor := _install_unadmitted(&"phase_guillotine")
	executor.begin_tick(GameWorld.DT, 0)
	executor.end_tick()
	world.player.position += Vector2(50, 0)
	executor.begin_tick(GameWorld.DT, 0)
	executor.end_tick()
	assert_eq(space._view.records.size(), 1)
	var row := space._view.records[0]
	assert_eq(row["kind"], &"plane_telegraph")
	assert_eq(row["end"], space.origin())
	assert_eq(row["pos"], space.origin() - Vector2(50, 0))
	executor.park_active(&"tunnel")
	assert_true(space._view.records.is_empty())
	assert_true(executor._causes.is_empty())
	world.player.position += Vector2(500, 0)
	executor.begin_tick(GameWorld.DT, 0)
	executor.end_tick()
	assert_true(space._view.records.is_empty(), "no plane is stitched across the transition")
