extends GutTest
## Drive PlayerController/CombatKit or native RailWeapons; only installation
## bypasses the pending catalog gate. No direct calls to the executor input API.

class Pilot extends RefCounted:
	var auto_fire := true
	var input := PlayerIntent.new()
	func read(_ctx: WorldContext, _can_buy: bool) -> PlayerIntent:
		return input


var world: GameWorld
var pilot: Pilot
var system: WeaponSystem
var executor: ArchetypeExecutor
var rail: RailWeapons
var cues: Array[Dictionary] = []
var old_scale: float


func before_each() -> void:
	old_scale = LayerBalance.forced_scale
	LayerBalance.forced_scale = 0.0
	pilot = Pilot.new()
	world = GameWorld.new()
	add_child_autofree(world)
	var rules := RuleSet.new()
	world.setup_run(preload("res://data/power_bar/classic.tres"), rules, 7, pilot)
	world.ctx.rules = rules
	world.set_physics_process(false)
	world.weapon_rack = WeaponRack.new()
	system = world.controller.weapons
	system.bind_rack(world.weapon_rack, 7)
	executor = system.archetype_executor
	world.player.global_position = Vector2(320, 250)
	rail = null
	cues.clear()
	EventBus.weapon_audio_requested.connect(_cue)


func after_each() -> void:
	EventBus.weapon_audio_requested.disconnect(_cue)
	if rail != null:
		rail.close()
	LayerBalance.forced_scale = old_scale


func _cue(fact: Dictionary) -> void:
	cues.append(fact)


func _count(phase: StringName) -> int:
	var count := 0
	for fact in cues:
		if fact.phase == phase:
			count += 1
	return count


func _install(id: StringName, evolutions: Array[StringName] = []) -> void:
	var build := world.weapon_rack.current()
	if ArchetypeRuntimeCatalog.admitted(id):
		assert_true(build.set_archetype(id, evolutions))
		executor._configure(0)
		return
	build.archetype_id = id
	build.evolution_ids = evolutions
	executor._configure(0)
	var definition := ArchetypeLibrary.load_dir().get_def(id)
	if definition == null:
		definition = load("res://data/archetypes_pending/%s.tres" % id) as ArchetypeDef
	var behaviour := ArchetypeRuntimeCatalog.instantiate(definition)
	ArchetypeRuntimeCatalog.configure_evolutions(behaviour, definition, evolutions)
	executor._behaviours[0] = behaviour


func _enter_rail() -> void:
	var mode := RearViewMode.new()
	add_child_autofree(mode)
	mode.flight = CampaignFlight.new(&"level_1", 7)
	mode.transition.phase = RearTransition.Phase.ACTIVE
	mode._health_current = 5.0
	mode._health_state = {"current": 5.0}
	rail = RailWeapons.new()
	mode.weapons = rail
	rail.bind(world, mode)


func _step(count: int, charge := false, fire := false) -> void:
	pilot.input = PlayerIntent.make(Vector2.ZERO, fire, false)
	pilot.input.charge = charge
	for i in count:
		if rail != null:
			rail.step(pilot.input, GameWorld.DT)
		else:
			world.ctx.time += GameWorld.DT
			world.controller.tick(GameWorld.DT, world.ctx)


func _records() -> int:
	return executor.behaviour_for(0).snapshot().records.size()


func test_side_manual_dedicated_hold_and_ordinary_primary_deploy_then_split() -> void:
	pilot.auto_fire = false
	_install(&"prismatic_choir")
	_step(1, true)
	assert_eq(_count(&"charge_start"), 1, "sustain starts before the first threshold")
	_step(16, true)
	assert_eq(_records(), 0)
	_step(1)
	assert_eq(_records(), 1)
	assert_eq(world.feel.kit.charge_shots, 0)
	assert_eq(world.feel.kit.staged_heat_calls, 1)
	assert_eq(_count(&"charge_sustain"), 1)
	assert_eq(_count(&"charge_threshold"), 1)
	assert_eq(_count(&"release"), 1)
	world.player.global_position.x -= 60.0
	_step(1, false, true)
	assert_eq(system.shots_fired, 1)
	assert_gt(world.bullets.count(BulletField.Team.PLAYER), 0)
	assert_eq(executor.budget.accepted_count, 2)
	assert_eq(_count(&"attack"), 1)


func test_side_short_tap_modal_and_heat_refusal_each_end_sustain_once() -> void:
	_install(&"void_anchors")
	_step(3, true)
	_step(1)
	_step(17, true)
	world.feel.kit.cancel_charge(&"modal")
	_step(20, true)
	_step(1)
	_step(17, true)
	world.feel.kit.heat.overheated = true
	world.feel.kit.heat.overheat_start_s = world.ctx.time
	_step(1)
	assert_eq(_count(&"charge_start"), 3)
	assert_eq(_count(&"cancel"), 3)
	assert_eq(_count(&"release"), 0)
	assert_eq(_records(), 0)
	assert_eq(world.feel.kit.charge_shots, 0)
	assert_eq(world.bullets.count(BulletField.Team.PLAYER), 0)


func test_side_passive_keeps_ordinary_fire_and_auto_completed_stock_volley() -> void:
	_install(&"orbital_foundry")
	_step(50, true, true)
	_step(1)
	assert_gt(system.shots_fired, 1)
	assert_eq(world.feel.kit.charge_shots, 1)
	assert_eq(_count(&"release"), 1)
	assert_eq(executor._charge_stages[0], 0)


func test_rail_short_tap_modal_heat_and_implosion_follow_the_same_input_policy() -> void:
	_install(&"void_anchors", [&"implosion"])
	_enter_rail()
	_step(4, true)
	_step(1)
	_step(17, true)
	rail.cancel_charge(&"modal")
	_step(17, true)
	_step(1)
	_step(17, true)
	rail.heat.overheated = true
	rail.heat.overheat_start_s = rail.clock
	_step(1)
	assert_eq(_records(), 0)
	assert_eq(_count(&"cancel"), 3)
	assert_eq(_count(&"release"), 0)
	rail.heat.overheated = false
	_step(17, true)
	_step(1)
	assert_eq(_records(), 1)
	_step(48, true)
	assert_eq(_records(), 1, "holding past stage two does not auto-complete")
	_step(1)
	assert_eq(_records(), 0)
	assert_eq(_count(&"release"), 2)
	assert_eq(rail.bullets.live.size(), 0)
	assert_eq(executor.budget.accepted_count, 1)


func test_rail_manual_hold_keeps_primary_and_never_releases_a_stock_burst() -> void:
	pilot.auto_fire = false
	_install(&"singularity_driver")
	_enter_rail()
	_step(17, true, true)
	assert_gt(rail.shots_fired, 0)
	assert_gt(rail.bullets.live.size(), 0)
	var before := rail.bullets.live.size()
	_step(1)
	assert_eq(rail.bullets.live.size(), before)
	assert_eq(_count(&"release"), 1)
	assert_eq(executor.budget.accepted_count, 1)
	assert_eq(String(executor.budget.history()[0].effect_id), "compression")


func test_side_and_rail_audio_report_the_selected_frozen_launch_plan() -> void:
	_install(&"blood_bloom")
	world.weapon_rack.current().set_modifier_picks([
		{"family": &"delivery", "id": &"spread", "priority": 10},
		{"family": &"delivery", "id": &"line", "priority": 1},
		{"family": &"element", "id": &"electric"},
		{"family": &"trigger", "id": &"on_destruction"}])
	_step(1, false, true)
	var side_cause := world.bullets.pools[BulletField.Team.PLAYER].causes[0] as Dictionary
	assert_true(side_cause.plan.is_read_only())
	assert_eq(_count(&"build"), 1)
	assert_eq(_count(&"attack"), 1)
	var side_fact := cues.back() as Dictionary
	assert_eq(side_fact.signature, side_cause.plan.presentation_signature)
	assert_eq(side_fact.element_ids, [&"electric"])
	assert_true(side_fact.modifier_ids.has(&"spread"))
	assert_false(side_fact.modifier_ids.has(&"line"))
	assert_true(side_fact.modifier_ids.has(&"on_destruction"))
	_enter_rail()
	_step(12, false, true)
	assert_gt(rail.shots_fired, 0)
	var rail_fact := cues.back() as Dictionary
	var launch := rail.bullets.live[0].launch as Dictionary
	assert_eq(rail_fact.phase, &"attack")
	assert_eq(rail_fact.signature, launch.plan.presentation_signature)
	assert_eq(rail_fact.element_ids, side_fact.element_ids)
	assert_eq(rail_fact.modifier_ids, side_fact.modifier_ids)
	assert_true(launch.plan.is_read_only())
