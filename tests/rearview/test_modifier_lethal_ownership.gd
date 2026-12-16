extends GutTest

const DT := 1.0 / 60.0
const SIDE := Vector2(300, 360)
const RAIL := Vector3(0, 0, 5)

class Pilot:
	extends RefCounted
	var auto_fire := true
	func read(_ctx: WorldContext, _buy: bool) -> PlayerIntent:
		return PlayerIntent.new()

var game: GameWorld
var mode: RearViewMode
var rail: RailWeapons
var side: WeaponSystem
var old_scale: float


func before_each() -> void:
	old_scale = LayerBalance.forced_scale
	LayerBalance.forced_scale = 1.0
	WeaveMods.clear_all()
	game = add_child_autofree(GameWorld.new())
	var rules := RuleSet.new()
	game.setup_run(preload("res://data/power_bar/classic.tres"), rules, 3, Pilot.new())
	game.ctx.rules = rules
	game.set_physics_process(false)
	game.weapon_rack = WeaponRack.new()
	side = game.controller.weapons
	side.bind_rack(game.weapon_rack)
	mode = add_child_autofree(RearViewMode.new())
	mode.flight = CampaignFlight.new(&"level_1", 7)
	mode.transition.phase = RearTransition.Phase.ACTIVE
	rail = RailWeapons.new()
	rail.bind(game, mode)


func after_each() -> void:
	rail.close()
	WeaveMods.clear_all()
	LayerBalance.forced_scale = old_scale


func _targets(hp: float, id: int = 1) -> Entity:
	var enemy := EnemyFactory.build(load("res://data/enemies/spinner.tres"), SIDE)
	game._add_entity(enemy)
	enemy.health().reset(hp)
	mode.rail_space.spawn(id, RAIL, Vector3.ZERO, 0.4)
	mode.entity_kinds[id] = &"drone"
	mode.flight.target_hp[id] = hp
	mode.flight.sprites[id] = "drone_a"
	rail.space.refresh()
	rail.space.remember()
	return enemy


func _launch(id: StringName, dot: bool = false) -> Dictionary:
	var rack := game.weapon_rack
	rack.current().from_capsules.assign([&"nova", &"nova", &"nova"])
	var picks: Array[Dictionary] = [{"family": &"trigger", "id": id}]
	if dot:
		picks.append({"family": &"element", "id": &"burn"})
	rack.current().set_modifier_picks(picks)
	WeaveMods.load_bank(rack.current())
	side.weave_view.refresh(side, game.ctx)
	rail.weave = side.weave
	var plan := side.weave_view.resolved_plan(side.weave)
	assert_eq(side.weave.stacks_of(&"nova"), 3)
	side.weave_view.note_shot(side, rail.main, SIDE)
	rail.layers.volley(rail, rail.main, RAIL)
	assert_same(side.weave_sim._pool[0].composition, plan)
	assert_same(rail.woven.live[0].composition, plan)
	return plan


func _step() -> void:
	side.weave_sim.tick(DT, game.ctx, 1.0)
	rail.layers.begin_tick(rail, DT)
	RailWeaponMotion.step(rail, DT)


func test_lethal_contacts_after_swap_and_slot_replacement_emit_one_original_ring() -> void:
	var enemy := _targets(0.01)
	var plan := _launch(&"nova")
	var rack := game.weapon_rack
	assert_true(rack.commit_swap(side.fusion, "A"))
	side.swap_volleys = rack.bonus_volleys
	rack.slots[0] = WeaponBuild.new()
	rack.current().set_modifier_picks([{"family": &"trigger", "id": &"mark"}])
	side.weave_view.refresh(side, game.ctx)
	rail.weave = side.weave
	assert_eq(side.weave_view.resolved_plan().slot, 1)
	assert_eq(plan.slot, 0)
	assert_true(plan.is_read_only())
	_step()
	assert_true(enemy.health().is_dead)
	assert_eq(mode.flight.kills, 1)
	assert_false(rail.space.exists(1))
	assert_eq(side.weave_sim.live_count, LayerBalance.MAX_VOLLEY)
	assert_eq(rail.woven.live.size(), LayerBalance.MAX_VOLLEY)
	for shot in side.weave_sim._pool:
		if shot.alive:
			assert_same(shot.composition, plan)
			assert_almost_eq(shot.damage, 1.4, 0.00001)
	for p in rail.woven.live:
		assert_same(p.composition, plan)
		assert_almost_eq(float(p.damage), 1.4, 0.00001)
	var next := _targets(0.01, 2)
	_step()
	assert_true(next.health().is_dead)
	assert_eq(mode.flight.kills, 2)
	assert_eq(side.weave_sim.live_count, LayerBalance.MAX_VOLLEY - 1)
	assert_eq(rail.woven.live.size(), LayerBalance.MAX_VOLLEY - 1)
	assert_eq(rail.payloads._count, 0)
	assert_eq(side.swap_volleys, 1)
	assert_eq(rail.swap_volleys, 1)


func test_rejected_contacts_and_unattributed_deaths_cannot_trigger_a_ring() -> void:
	var enemy := _targets(0.01)
	enemy.health().invulnerable_time = 2.0
	mode.entity_kinds[1] = &"guardian"
	mode.flight.guardian_id = 1
	_launch(&"on_destruction")
	EventBus.enemy_destroyed.emit(&"spinner", SIDE, 1)
	assert_eq(side.weave_sim.live_count, 1)
	_step()
	assert_false(enemy.health().is_dead)
	assert_eq(mode.flight.kills, 0)
	assert_lte(side.weave_sim.live_count, 1)
	assert_lte(rail.woven.live.size(), 1)


func test_lethal_dot_after_replacement_uses_catalog_destruction_at_launch() -> void:
	var enemy := _targets(rail.main.damage * 1.001)
	var plan := _launch(&"on_destruction", true)
	_step()
	assert_false(enemy.health().is_dead)
	assert_eq(mode.flight.kills, 0)
	game.weapon_rack.slots[0] = WeaponBuild.new()
	side.weave_view.refresh(side, game.ctx)
	assert_false(is_same(side.weave_view.resolved_plan(), plan))
	_step()
	assert_true(enemy.health().is_dead)
	assert_eq(mode.flight.kills, 1)
	assert_eq(side.weave_sim.live_count, LayerBalance.MAX_VOLLEY)
	assert_eq(rail.woven.live.size(), LayerBalance.MAX_VOLLEY)
	assert_same(side.weave_sim._pool[0].composition, plan)
	assert_same(rail.woven.live[0].composition, plan)
