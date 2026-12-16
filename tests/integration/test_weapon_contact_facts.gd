extends GutTest
## Accepted ordinary contacts use their launch owner, not the currently held gun.

var world: GameWorld
var system: WeaponSystem
var executor: ArchetypeExecutor
var observer: Observer


class Pilot extends RefCounted:
	func read(_world: WorldContext, _can_buy: bool) -> PlayerIntent:
		return PlayerIntent.new()


class Observer extends ArchetypeBehaviour:
	var hits: Array[EffectEvent] = []
	var kills: Array[EffectEvent] = []
	func on_hit(event: EffectEvent) -> void:
		hits.append(event)
	func on_kill(event: EffectEvent) -> void:
		kills.append(event)
	func outputs() -> Array:
		return []


func before_each() -> void:
	world = GameWorld.new()
	add_child(world)
	world.setup_run(preload("res://data/power_bar/classic.tres"), RuleSet.new(), 3, Pilot.new())
	world.set_physics_process(false)
	system = world.controller.weapons
	var rack := WeaponRack.new()
	rack.current().archetype_id = &"blood_bloom"
	system.bind_rack(rack, 7)
	executor = system.archetype_executor
	observer = Observer.new()
	executor._behaviours[0] = observer
	executor.begin_tick(GameWorld.DT, 0)


func after_each() -> void:
	world.free()


func _target(offset: Vector2, hp: float = 30.0) -> Hitbox:
	var def := EnemyDef.new()
	def.id = &"contact_target"
	def.hp = hp
	def.hitbox_radius = 10.0
	def.move = MoveDef.new()
	def.move.velocity = Vector2.ZERO
	var entity := EnemyFactory.build(def, executor.space.origin() + offset)
	world._add_entity(entity)
	return entity.get_component(Hitbox) as Hitbox


func _fire(id: StringName) -> void:
	WeaponSystemFire.fire(system, WeaponLibrary.get_weapon(id), world.ctx, [executor.space.origin()])


func _advance_shots(ticks: int = 20) -> void:
	for i in ticks:
		world.bullets.step(GameWorld.DT)
		world._resolve_player_shots()


func test_passive_identity_keeps_live_primary_fire_and_original_slot_lethal_fact() -> void:
	var target := _target(Vector2(100, 0), 0.25)
	var at := target.global_position
	assert_false(system.has_archetype_main(), "passive identity augments the ordinary gun")
	system.update(GameWorld.DT, world.ctx, true, [executor.space.origin()], world.controller.receiver.bar)
	assert_gt(world.bullets.count(BulletField.Team.PLAYER), 0)
	var pool := world.bullets.pools[BulletField.Team.PLAYER]
	var launch := (pool.causes[0] as Dictionary)["event"] as EffectEvent
	executor.park_active(&"swap")
	system.rack.active = 1
	executor.begin_tick(GameWorld.DT, 1)
	_advance_shots()
	assert_eq(observer.hits.size(), 1)
	assert_eq(observer.kills.size(), 1)
	var fact := observer.kills[0]
	assert_eq(fact.payload["slot"], 0)
	assert_eq(fact.payload["death_pos"], at)
	assert_eq(fact.payload["contact_pos"].y, at.y)
	assert_eq(fact.damage, 0.25)
	assert_gt(float(fact.payload["overkill"]), 0.0)
	assert_eq(launch.damage, 0.0, "accepted facts cannot mutate the launch record")
	assert_eq(world.stats.kills, 1)


func test_chain_and_beam_report_actual_effective_damage_with_electric_classification() -> void:
	var target := _target(Vector2(120, 0))
	_fire(&"arc")
	assert_eq(observer.hits.size(), 1)
	assert_eq(observer.hits[0].damage_kind, &"electric")
	var before := target.health().hp
	WeaponSystemFire.tick_beam(system, GameWorld.DT, world.ctx,
		WeaponLibrary.get_weapon(&"laser"), [executor.space.origin()])
	assert_eq(observer.hits.size(), 2)
	assert_almost_eq(observer.hits[1].damage, before - target.health().hp, 0.00001)
	assert_true(observer.kills.is_empty())


func test_rail_and_ripple_contacts_report_once_for_each_real_damage_application() -> void:
	var target := _target(Vector2(120, 0), 100.0)
	_fire(&"rail")
	assert_eq(observer.hits.size(), 1)
	_fire(&"ripple")
	var launch := system.ripples[0].cause["event"] as EffectEvent
	executor.park_active(&"swap")
	system.rack.active = 1
	executor.begin_tick(GameWorld.DT, 1)
	for i in 30:
		system._tick_ripples(GameWorld.DT, world.ctx)
	assert_eq(observer.hits.size(), 2)
	assert_eq(observer.hits[1].effect_id, &"ripple")
	assert_eq(observer.hits[1].payload["slot"], 0)
	assert_eq(launch.damage, 0.0)
	assert_lt(target.health().hp, 100.0)


func test_missile_fragments_keep_launch_owner_and_report_real_impacts_after_swap() -> void:
	_target(Vector2(65, 10), 100.0)
	_fire(&"missile_spread")
	var launch := (system.missiles.live[0] as MissileSwarm.Missile).cause["event"] as EffectEvent
	executor.park_active(&"swap")
	system.rack.active = 1
	executor.begin_tick(GameWorld.DT, 1)
	for i in 30:
		system.missiles.tick(GameWorld.DT, world.ctx)
		if system.missiles.fragments_spawned > 0:
			break
	assert_gt(observer.hits.size(), 0)
	assert_eq(system.missiles.fragments_spawned, 6)
	for item: MissileSwarm.Missile in system.missiles.live:
		assert_eq(item.cause["slot"], 0)
		assert_eq(item.cause["event"], launch)
	assert_eq(observer.hits[0].payload["slot"], 0)


func test_rejected_damage_and_replaced_identity_cannot_feed_hit_or_kill_consumers() -> void:
	var target := _target(Vector2(100, 0))
	target.health().invulnerable_time = 10.0
	_fire(&"rail")
	assert_true(observer.hits.is_empty())
	target.health().invulnerable_time = 0.0
	_fire(&"shot")
	var before := target.health().hp
	system.rack.current().archetype_id = &"orbital_foundry"
	_advance_shots()
	assert_lt(target.health().hp, before, "ordinary in-flight damage still lands")
	assert_true(observer.hits.is_empty(), "the new identity cannot inherit old shots")
	assert_true(observer.kills.is_empty())


func test_real_blood_bloom_receives_death_position_and_damages_neighbour_on_next_tick() -> void:
	var definition := load("res://data/archetypes_pending/blood_bloom.tres") as ArchetypeDef
	var blood := ArchetypeRuntimeCatalog.instantiate(definition) as BloodBloomBehaviour
	executor._behaviours[0] = blood
	_target(Vector2(65, 0), 0.25)
	var neighbour := _target(Vector2(65, 50))
	_fire(&"shot")
	_advance_shots()
	assert_eq(world.stats.kills, 1)
	executor.begin_tick(GameWorld.DT, 0)
	executor.end_tick()
	assert_eq(neighbour.health().hp, 26.0)
	assert_eq(executor.route_refusals, 0)
