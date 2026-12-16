extends GutTest
## P2 exercises real campaign HP, hostile RailSpace and player RailWeaponPool.
## Install behaviours directly only to bypass the separate P3 acquisition gate.

class Pilot:
	extends RefCounted
	var auto_fire := true
	func read(_ctx: WorldContext, _buy: bool) -> PlayerIntent:
		return PlayerIntent.new()


class Observer:
	extends ArchetypeBehaviour
	var hits: Array[EffectEvent] = []
	var kills: Array[EffectEvent] = []
	func on_hit(event: EffectEvent) -> void:
		hits.append(event)
	func on_kill(event: EffectEvent) -> void:
		kills.append(event)
	func outputs() -> Array[Dictionary]:
		return []


var world: GameWorld
var mode: RearViewMode
var flight: CampaignFlight
var runtime: RailWeapons
var space: RailArchetypeSpace
var executor: ArchetypeExecutor
var old_scale: float


func before_each() -> void:
	old_scale = LayerBalance.forced_scale
	LayerBalance.forced_scale = 0.0
	world = GameWorld.new()
	add_child_autofree(world)
	var rules := RuleSet.new()
	world.setup_run(preload("res://data/power_bar/classic.tres"), rules, 3, Pilot.new())
	world.ctx.rules = rules
	world.set_physics_process(false)
	world.weapon_rack = WeaponRack.new()
	world.controller.weapons.bind_rack(world.weapon_rack, 7)
	executor = world.controller.weapons.archetype_executor
	mode = RearViewMode.new()
	add_child_autofree(mode)
	flight = CampaignFlight.new(&"level_1", 7)
	mode.flight = flight
	mode.transition.phase = RearTransition.Phase.ACTIVE
	mode._health_current = 5.0
	mode._health_state = {"current": 5.0}
	runtime = RailWeapons.new()
	mode.weapons = runtime
	runtime.bind(world, mode)
	space = runtime.archetype


func after_each() -> void:
	runtime.close()
	LayerBalance.forced_scale = old_scale


func _install(id: StringName, evolutions: Array[StringName] = []) -> void:
	var build := world.weapon_rack.current()
	build.archetype_id = id
	build.evolution_ids = evolutions
	executor._configure(0)
	var definition := ArchetypeLibrary.load_dir().get_def(id)
	if definition == null:
		definition = load("res://data/archetypes_pending/%s.tres" % id) as ArchetypeDef
	var behaviour := ArchetypeRuntimeCatalog.instantiate(definition)
	ArchetypeRuntimeCatalog.configure_evolutions(behaviour, definition, evolutions)
	executor._behaviours[0] = behaviour


func _target(id: int, offset: Vector3, hp := 20.0, guardian := false) -> void:
	mode.rail_space.spawn(id, mode.player_position + offset, Vector3.ZERO, 0.3)
	mode.entity_kinds[id] = &"guardian" if guardian else &"drone"
	flight.target_hp[id] = hp
	flight.sprites[id] = "miniboss_idle" if guardian else "drone_a"
	if guardian:
		flight.guardian_id = id
		flight.guardian_hp = hp
	runtime.space.refresh()


func _shot(id: int, offset: Vector3, sprite := "shot_reflectable") -> void:
	mode.rail_space.spawn(id, mode.player_position + offset, Vector3.FORWARD, 0.15)
	mode.entity_kinds[id] = &"obstacle"
	flight.sprites[id] = sprite


func _step(count: int, fire := false, charge := false) -> void:
	var input := PlayerIntent.make(Vector2.ZERO, fire, false)
	input.charge = charge
	for i in count:
		runtime.step(input, GameWorld.DT)


func test_rail_and_side_same_route_operations_return_same_accepted_facts() -> void:
	var side := world.controller.weapons.horizontal_archetype
	var definition := EnemyDef.new()
	definition.id = &"parity"
	definition.hp = 5.0
	definition.hitbox_radius = 12.0
	world._add_entity(EnemyFactory.build(definition, side.origin() + Vector2(60, 0)))
	_target(7, Vector3.BACK * 1.5, 5.0)
	var route := ArchetypeRuntimeCatalog.route(&"singularity_driver", &"compression")
	var event := EffectEvent.new()
	event.archetype_id = &"singularity_driver"
	event.effect_id = &"compression"
	event.damage = 8.0
	event.payload = {"pos": side.origin(), "aim": Vector2.RIGHT}
	var horizontal := side.apply_region_damage(event, route.shape)
	event.payload.pos = space.origin()
	var rail := space.apply_region_damage(event, route.shape)
	assert_eq(rail.size(), 1)
	assert_eq(horizontal.size(), 1)
	for key in ["accepted", "damage", "overkill", "killed", "contact"]:
		assert_eq(rail[0][key], horizontal[0][key], key)
	assert_eq(rail[0].damage, 5.0)
	assert_eq(rail[0].overkill, 3.0)


func test_rail_live_projectiles_impulse_capture_release_and_intercept_use_pool_authority() -> void:
	_shot(14, Vector3.BACK, "shot_unreflectable")
	_shot(10, Vector3.BACK)
	_shot(12, Vector3.BACK)
	_shot(11, Vector3.BACK, "obstacle_gate")
	_target(8, Vector3.BACK * 3.0)
	assert_true(space.apply_target_impulse(8, Vector2.LEFT * 10.0))
	assert_lt(mode.rail_space.velocities[mode.rail_space.find_id(8)].z, 0.0)
	var rows := space.projectiles()
	assert_eq(rows.size(), 3)
	assert_eq(rows[0].pos, Vector2(40, 0))
	assert_eq(rows[0].vel, Vector2(-40, 0))
	assert_true(space.take_incoming().is_empty())
	assert_false(space.remove_projectile(rows[2].id, &"intercept"))
	assert_false(space.capture_projectile(rows[2].id, {}))
	assert_true(space.remove_projectile(rows[0].id, &"intercept"))
	assert_false(space.nudge_projectile(rows[0].id, Vector2.ONE))
	var id := int(rows[1].id)
	assert_true(space.nudge_projectile(id, Vector2.DOWN * 10.0))
	assert_eq(mode.rail_space.velocities[mode.rail_space.find_id(12)].x, 0.25)
	var event := EffectEvent.new()
	event.damage = 1.5
	var cause := {"cause_id": 33, "event": event, "slot": 0}
	assert_true(space.capture_projectile(id, cause))
	assert_eq(mode.rail_space.find_id(12), -1)
	assert_true(space.hold_projectile(id, Vector2.ONE))
	assert_true(space.release_projectile(id, Vector2.ZERO, Vector2.RIGHT * 400.0, 1.5, cause))
	assert_false(space.hold_projectile(id, Vector2.ZERO))
	assert_eq(runtime.bullets.live[0].velocity, Vector3.BACK * 10.0)
	_step(22)
	assert_eq(flight.target_hp[8], 18.5)
	assert_eq(mode.current_score(), 0)
	assert_eq(runtime.payloads.procs, 0)


func test_rail_graze_facts_are_unique_edge_clearance_and_exclude_direct_hits() -> void:
	_shot(1, Vector3.RIGHT * 0.52)
	_shot(2, Vector3.ZERO)
	_shot(3, Vector3.BACK * 0.55)
	_shot(4, Vector3.RIGHT * 0.55, "hazard_a")
	var id := int(space.projectiles()[0].id)
	mode._resolve_entities()
	var facts := space.take_graze_facts()
	assert_eq(mode.current_health(), 4.0)
	assert_eq(facts.size(), 1)
	assert_eq(facts[0].id, id)
	assert_almost_eq(float(facts[0].gap), 2.0, 0.0001)
	assert_true(facts[0].perfect)
	space.reset_context()
	mode._resolve_entities()
	assert_true(space.take_graze_facts().is_empty())
	_install(&"storm_harvester")
	_target(9, Vector3.BACK * 3.0, 30.0)
	for i in 3:
		_shot(20 + i, Vector3.LEFT * 0.65)
	mode._resolve_entities()
	_step(2)
	assert_eq(flight.target_hp[9], 6.0)
	assert_eq(mode.current_score(), 0)


func test_rail_region_damage_respects_guardian_weakpoint_and_effective_damage() -> void:
	_target(7, Vector3.BACK * 2.0, 3.0, true)
	_target(8, Vector3.BACK * 2.0 + Vector3.UP * 2.0)
	assert_false(space.apply_target_impulse(7, Vector2.ONE))
	var event := EffectEvent.new()
	event.damage = 7.0
	event.payload = {"start": [0, 0], "end": [120, 0], "width": 12.0}
	var contacts := space.apply_region_damage(event, &"segment")
	assert_eq(contacts.size(), 1)
	assert_false(contacts[0].accepted)
	assert_eq(flight.guardian_hp, 3.0)
	flight.sprites[7] = "miniboss_weakpoint"
	event.payload = {"pos": [80, 0], "radius": 12.0}
	contacts = space.apply_region_damage(event, &"circle")
	assert_eq(contacts.size(), 1)
	assert_true(contacts[0].killed)
	assert_eq(contacts[0].damage, 3.0)
	assert_eq(contacts[0].overkill, 4.0)
	assert_eq(flight.damage_total, 3.0)
	assert_eq(flight.target_hp[8], 20.0)
	assert_eq(mode.current_score(), 100)
	assert_true(space.apply_region_damage(event, &"circle").is_empty())


func test_rail_heal_clamps_current_health_without_reward() -> void:
	_shot(1, Vector3.ZERO)
	mode._resolve_entities()
	var event := EffectEvent.new()
	event.payload = {"heal": 3.0}
	assert_eq(space.heal_player(event).restored, 1.0)
	assert_false(space.heal_player(event).accepted)
	assert_eq(mode.current_health(), 5.0)
	assert_eq(mode._health_state.current, 5.0)
	assert_eq(mode.current_score(), 0)
	assert_eq(world.lives, 3)
	mode._health_current = 0.0
	assert_false(space.heal_player(event).accepted)


func test_rail_movement_dash_and_charge_facts_survive_or_reset_at_boundaries() -> void:
	_install(&"singularity_driver")
	var input := PlayerIntent.make(Vector2.RIGHT, false, false)
	input.dash = true
	input.charge = true
	flight.steer(mode, input)
	mode._tick_session(GameWorld.DT)
	var first := space.origin()
	mode._tick_session(GameWorld.DT)
	var context := executor._contexts[0]
	assert_true(context.dashing)
	assert_eq(context.previous_position, first)
	assert_ne(space.origin(), first)
	assert_eq(context.player_radius, mode.PLAYER_RADIUS / RailWeaponSpace.UNITS)
	_step(40, false, true)
	assert_gt(executor._charge_stages[0], 0)
	runtime.cancel_charge(&"pause")
	assert_eq(executor._charge_stages[0], 0)
	mode.player_position.x = -1.5
	_step(1)
	assert_eq(executor._contexts[0].previous_position, space.origin())
	assert_eq(runtime.charge_wiring.model.release_count, 0)
	_step(90, false, true)
	_step(1)
	assert_eq(runtime.charge_wiring.model.release_count, 1)
	assert_true(runtime.bullets.live.is_empty())


func test_rail_constructs_prisms_anchors_wells_present_and_retire_by_space_owner() -> void:
	var rows: Array[Dictionary] = []
	for kind: StringName in [&"prism", &"anchor", &"well_spawn", &"orbital_construct", &"plane_telegraph"]:
		rows.append({"id": rows.size() + 1, "kind": kind, "pos": Vector2.ONE, "radius": 8.0})
	ArchetypeRequests.sync_constructs(executor, 0, rows)
	ArchetypeRequests.sync_constructs(executor, 0, rows)
	assert_eq(runtime.effects.live.size(), 5)
	assert_eq(executor._causes.size(), 5)
	executor.park_active(&"swap")
	assert_true(runtime.effects.live.is_empty())
	_install(&"graviton_well", [&"perihelion_engine"])
	_shot(5, Vector3.BACK * 1.25)
	_step(1, true)
	_step(1)
	assert_eq(space.operations.held.size(), 1)
	assert_eq(runtime.effects.live.size(), 2)
	_step(49)
	assert_true(space.operations.held.is_empty())
	assert_eq(runtime.bullets.live.size(), 1)
	assert_eq(runtime.bullets.live[0].cause.event.damage, 1.5)
	executor.park_active(&"swap")
	assert_eq(runtime.bullets.live.size(), 1)
	assert_true(runtime.effects.live.is_empty())
	runtime.close()
	assert_true(executor._causes.is_empty())
	assert_eq(executor.budget.secondary_count, 0)


func test_rail_public_space_contact_routes_hit_kill_to_original_slot_without_duplicate() -> void:
	var old := Observer.new()
	var next := Observer.new()
	executor._behaviours = [old, next]
	_target(17, Vector3.BACK * 3.0, 0.5)
	_step(1, true)
	assert_false(runtime.bullets.live.is_empty())
	executor.park_active(&"swap")
	world.weapon_rack.active = 1
	_step(22)
	assert_eq(old.hits.size(), 1)
	assert_eq(old.kills.size(), 1)
	assert_eq(old.hits[0].damage, 0.5)
	assert_eq(old.kills[0].payload.death_pos, Vector2(120, 0))
	assert_eq(old.kills[0].payload.slot, 0)
	assert_eq(old.kills[0].source_id, world.player.get_instance_id())
	assert_true(next.hits.is_empty())
	assert_eq(flight.kills, 1)
	assert_eq(mode.current_score(), 100)


func test_rail_chrono_echo_has_real_pool_lifetime_and_no_recursive_procs() -> void:
	_install(&"chrono_fracture", [&"last_tuesday_paradox"])
	_target(23, Vector3.BACK * 1.5, 0.1)
	_step(1, true)
	_step(34)
	var chrono := executor.behaviour_for(0) as ChronoFractureBehaviour
	assert_eq(chrono.counters().recorded_total, 1)
	assert_eq(chrono.counters().echo_kills_total, 1)
	assert_eq(executor.budget.secondary_count, 0)
	assert_eq(runtime.payloads.procs, 0)
	assert_eq(runtime.layers.procs, 0)
