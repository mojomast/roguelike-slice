extends GutTest
## P1 pre-admission integration. Drive ChargeWiring's real fixed-step release
## payload into the shared API; no test-only deploy/split/collapse flags.

var world: GameWorld
var system: WeaponSystem
var executor: ArchetypeExecutor
var charge := ChargeWiring.new()
var phases: Array[StringName] = []


class Pilot extends RefCounted:
	func read(_world: WorldContext, _can_buy: bool) -> PlayerIntent:
		return PlayerIntent.new()


func before_each() -> void:
	world = GameWorld.new()
	add_child(world)
	world.setup_run(preload("res://data/power_bar/classic.tres"), RuleSet.new(), 7, Pilot.new())
	world.set_physics_process(false)
	world.player.global_position = Vector2(300, 250)
	system = world.controller.weapons
	executor = system.archetype_executor
	charge = ChargeWiring.new()
	charge.stage_changed.connect(system._on_charge_stage)
	phases.clear()
	EventBus.weapon_audio_requested.connect(_cue)


func after_each() -> void:
	EventBus.weapon_audio_requested.disconnect(_cue)
	world.free()


func _cue(fact: Dictionary) -> void:
	phases.append(fact.phase)


func _install(id: StringName, evolutions: Array[StringName] = []) -> void:
	var rack := WeaponRack.new()
	rack.current().archetype_id = id
	rack.current().evolution_ids = evolutions
	system.rack = rack
	executor.bind_rack(rack, 7)
	executor.bind_space(system.horizontal_archetype)
	if executor.behaviour_for(0) == null:
		var definition := load("res://data/archetypes_pending/%s.tres" % id) as ArchetypeDef
		var behaviour := ArchetypeRuntimeCatalog.instantiate(definition)
		ArchetypeRuntimeCatalog.configure_evolutions(behaviour, definition, evolutions)
		executor._behaviours[0] = behaviour
	assert_false(system.has_archetype_main(), "ordinary primary stays enabled")


func _target(at: Vector2) -> Health:
	var def := EnemyDef.new()
	def.id = &"control_target"
	def.hp = 200.0
	def.hitbox_radius = 6.0
	def.move = MoveDef.new()
	def.move.kind = MoveDef.Kind.LINEAR
	def.move.velocity = Vector2.ZERO
	var entity := EnemyFactory.build(def, at)
	world._add_entity(entity)
	return (entity.get_component(Hitbox) as Hitbox).health()


func _charge_tick(held: bool, allowed: bool = true) -> Dictionary:
	executor.begin_tick(GameWorld.DT, 0)
	var payload := charge.tick(GameWorld.DT, false, held, ChargeWiring.DEFAULT_STAGES,
		ChargeStageModel.Mode.AUTO_FIRE)
	if charge.model.is_charging():
		executor.note_charge_started()
	if not payload.is_empty():
		assert_true(executor.release_charge(payload, allowed))
	executor.end_tick()
	return payload


func _hold(ticks: int) -> void:
	for i in ticks:
		_charge_tick(true)


func _release_after(ticks: int) -> Dictionary:
	_hold(ticks)
	return _charge_tick(false)


func test_charge_places_one_prism_and_one_ordinary_primary_splits_into_two_nonrecursive_rays() -> void:
	_install(&"prismatic_choir", [&"spectrum"])
	var optic := executor.space.origin()
	var payload := _release_after(17)
	assert_eq(payload.stage, 1)
	assert_eq(executor.behaviour_for(0).snapshot().records.size(), 1)
	assert_eq(world.bullets.count(BulletField.Team.PLAYER), 0)
	var left := _target(optic + Vector2.RIGHT.rotated(-0.28) * 150.0)
	var right := _target(optic + Vector2.RIGHT.rotated(0.28) * 150.0)
	var outside := _target(optic + Vector2(150, 0))
	world.player.global_position.x -= 60.0
	executor.note_primary_fire(10.0, false)
	executor.end_tick()
	assert_eq(executor.budget.accepted_count, 0)
	system.update(GameWorld.DT, world.ctx, true, [executor.space.origin()], world.controller.receiver.bar)
	assert_eq(system.shots_fired, 1)
	assert_gt(world.bullets.count(BulletField.Team.PLAYER), 0)
	var gun := system.main_weapon(world.controller.receiver.bar)
	var damage := gun.pattern.bullet.damage
	# P1 fixture forwards the accepted primary until WeaponSystem owns this call.
	if not ArchetypeRuntimeCatalog.admitted(&"prismatic_choir"):
		executor.note_primary_fire(damage, true)
	executor.end_tick()
	executor.end_tick()
	assert_eq(executor.budget.accepted_count, 2)
	for row in executor.budget.history():
		assert_eq(String(row.effect_id), "split_ray")
		assert_eq(String(row.damage_kind), "solar")
		assert_true(row.payload.split)
	assert_almost_eq(left.hp, 200.0 - damage * 0.45, 0.001)
	assert_almost_eq(right.hp, 200.0 - damage * 0.45, 0.001)
	assert_eq(outside.hp, 200.0)
	assert_eq(phases.count(&"release"), 1)
	assert_eq(phases.count(&"impact"), 1)


func test_stage_one_deploys_anchors_and_stage_two_implosion_spends_each_once() -> void:
	_install(&"void_anchors", [&"implosion"])
	var start := executor.space.origin()
	_release_after(17)
	world.player.global_position.x += 200.0
	_release_after(17)
	var midpoint := _target(start + Vector2(100, 0))
	var near_first := _target(start + Vector2(0, 45))
	var near_last := _target(start + Vector2(200, 45))
	_charge_tick(false)
	assert_eq(midpoint.hp, 191.0)
	assert_eq(near_first.hp, 200.0)
	var payload := _release_after(44)
	assert_eq(payload.stage, 2)
	executor.release_charge(payload)
	executor.end_tick()
	assert_eq(near_first.hp, 182.0)
	assert_eq(near_last.hp, 182.0)
	assert_eq(executor.behaviour_for(0).snapshot().records.size(), 0)
	assert_eq(executor._causes.size(), 0)
	assert_eq(phases.count(&"release"), 3)
	assert_eq(world.bullets.count(BulletField.Team.PLAYER), 0)


func test_short_hold_refusal_and_cancel_never_place_an_anchor_or_fire_a_release() -> void:
	_install(&"void_anchors")
	_release_after(4)
	_hold(20)
	_charge_tick(false, false)
	_hold(20)
	charge.cancel(&"typing")
	executor.cancel_charge(&"typing")
	_hold(20)
	assert_true(_charge_tick(false).is_empty())
	assert_eq(phases.count(&"release"), 0)
	assert_eq(phases.count(&"cancel"), 3)
	assert_eq(executor.behaviour_for(0).snapshot().records.size(), 0)
	_release_after(44)
	assert_eq(executor.behaviour_for(0).snapshot().records.size(), 1, "no free Implosion")


func test_compression_requires_a_fresh_release_after_cancel_or_restore() -> void:
	_install(&"singularity_driver", [&"remnant"])
	var health := _target(executor.space.origin() + Vector2(120, 0))
	_hold(44)
	var snapshot := executor.rack.capture_executor()
	charge.cancel(&"pause")
	executor.cancel_charge(&"pause")
	executor.restore(snapshot)
	_charge_tick(false)
	executor.fire_main()
	executor.end_tick()
	assert_eq(health.hp, 200.0)
	var spent := _release_after(44)
	assert_eq(health.hp, 175.0)
	assert_eq(executor.behaviour_for(0).snapshot().meter, 12)
	executor.restore(executor.rack.capture_executor())
	_charge_tick(false)
	executor.release_charge(spent)
	executor.note_primary_fire(10.0)
	executor.end_tick()
	assert_eq(health.hp, 175.0)
	assert_eq(executor.behaviour_for(0).snapshot().meter, 12)
	assert_eq(phases.count(&"release"), 1)
