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
var gun: WeaponDef


func before_each() -> void:
	old_scale = LayerBalance.forced_scale
	LayerBalance.forced_scale = 1.0
	WeaveMods.clear_all()
	game = add_child_autofree(GameWorld.new())
	var rules := RuleSet.new()
	game.setup_run(preload("res://data/power_bar/classic.tres"), rules, 3, Pilot.new())
	game.ctx.rules = rules
	game.set_physics_process(false)
	side = game.controller.weapons
	game.weapon_rack = WeaponRack.new()
	side.bind_rack(game.weapon_rack)
	mode = add_child_autofree(RearViewMode.new())
	mode.flight = CampaignFlight.new(&"level_1", 7)
	mode.transition.phase = RearTransition.Phase.ACTIVE
	rail = RailWeapons.new()
	rail.bind(game, mode)
	gun = rail.main.duplicate()
	gun.damage = 10.0


func after_each() -> void:
	rail.close()
	WeaveMods.clear_all()
	LayerBalance.forced_scale = old_scale


func _select(id: StringName, explode: bool = false) -> Dictionary:
	var picks: Array[Dictionary] = [{"family": &"transformation", "id": id}]
	if explode:
		picks.append({"family": &"trigger", "id": &"on_hit"})
	game.weapon_rack.current().set_modifier_picks(picks)
	side.weave_view.refresh(side, game.ctx)
	rail.weave = side.weave
	return side.weave_view.resolved_plan()


func _targets(hp: float, id: int = 1) -> Entity:
	var enemy := EnemyFactory.build(load("res://data/enemies/spinner.tres"), SIDE)
	game._add_entity(enemy)
	enemy.health().reset(hp)
	mode.rail_space.spawn(id, RAIL, Vector3.ZERO, 0.4)
	mode.entity_kinds[id] = &"drone"
	mode.flight.target_hp[id] = hp
	mode.flight.sprites[id] = "drone_a"
	rail.space.refresh()
	return enemy


func _fire() -> void:
	side.weave_view.note_shot(side, gun, SIDE)
	rail.layers.volley(rail, gun, RAIL)


func _step(count: int) -> void:
	for i in count:
		side.weave_sim.tick(DT, game.ctx, 1.0)
		rail.layers.begin_tick(rail, DT)
		RailWeaponMotion.step(rail, DT)


func test_orbiters_follow_the_moving_ship_instead_of_drifting_forward() -> void:
	_select(&"projectiles_to_orbiters")
	_fire()
	game.ctx.player_pos = SIDE + Vector2(30, 20)
	mode.player_position = RAIL + Vector3(0.4, 0.2, 0)
	_step(10)
	var shot := side.weave_sim._pool[0]
	var p := rail.woven.live[0]
	assert_almost_eq(shot.pos.distance_to(game.ctx.player_pos), 34.0, 0.001)
	assert_almost_eq(mode.player_position.distance_to(p.position) / rail.UNITS, 34.0, 0.001)
	assert_almost_eq(shot.orbit_angle, float(p.phase), 0.001)
	assert_gt(shot.orbit_angle, 1.0)


func test_pulse_damage_and_spacing_replace_ordinary_cadence_in_both_spaces() -> void:
	var plan := _select(&"beam_to_pulses")
	for i in 5:
		assert_eq(side.weave_sim.charge.beam_dt(plan, DT), 0.0)
	assert_almost_eq(side.weave_sim.charge.beam_dt(plan, DT), 6.0 * DT, 0.0001)
	var enemy := _targets(100.0)
	_fire()
	_step(1)
	assert_almost_eq(enemy.health().hp, 80.0, 0.001)
	assert_almost_eq(float(mode.flight.target_hp[1]), 80.0, 0.001)
	side.weave_view._gap -= LayerBalance.VOLLEY_GAP
	rail.weave_gap -= LayerBalance.VOLLEY_GAP
	_fire()
	assert_eq(side.weave_sim.live_count, 0)
	assert_eq(rail.woven.live.size(), 0)


func test_fields_redistribute_one_authored_explosion_over_three_contacts() -> void:
	_select(&"explosions_to_fields", true)
	var enemy := _targets(100.0)
	_fire()
	_step(1)
	var total := gun.damage * LayerLibrary.layer(&"explode").damage_scale
	for i in 4:
		var hp := 90.0 - total * i / 3.0
		assert_almost_eq(enemy.health().hp, hp, 0.001)
		assert_almost_eq(float(mode.flight.target_hp[1]), hp, 0.001)
		_step(6)
	assert_almost_eq(enemy.health().hp, 90.0 - total, 0.001)
	assert_almost_eq(float(mode.flight.target_hp[1]), 90.0 - total, 0.001)


func test_only_actual_excess_returns_once_after_a_delay_in_both_spaces() -> void:
	_select(&"excess_to_delayed")
	var victim := _targets(7.0)
	_fire()
	_step(1)
	assert_true(victim.health().is_dead)
	assert_eq(mode.flight.kills, 1)
	var next := _targets(10.0, 2)
	_step(5)
	assert_eq(next.health().hp, 10.0)
	assert_eq(mode.flight.target_hp[2], 10.0)
	_step(1)
	assert_eq(next.health().hp, 7.0)
	assert_eq(mode.flight.target_hp[2], 7.0)
	_step(12)
	assert_eq(next.health().hp, 7.0)
	assert_eq(mode.flight.target_hp[2], 7.0)


func test_motion_charges_only_the_next_volley_across_either_handoff() -> void:
	_select(&"movement_to_energy")
	side.weave_view.note_shot(side, gun, SIDE)
	_step(9)
	rail.layers.volley(rail, gun, RAIL)
	assert_almost_eq(float(rail.woven.live[0].damage), 12.0, 0.001)
	side.weave_sim._free_shot(side.weave_sim._pool[0])
	_step(9)
	side.weave_view._gap = 0.0
	side.weave_view.note_shot(side, gun, SIDE)
	assert_almost_eq(side.weave_sim._pool[0].damage, 12.0, 0.001)
	rail.weave_gap = 0.0
	rail.layers.volley(rail, gun, RAIL)
	assert_eq(rail.woven.live[1].damage, 10.0)


func test_perfect_refund_crosses_perspectives_and_cannot_be_spent_twice() -> void:
	var plan := _select(&"reflect_to_charge")
	var fact := {"id": 1, "tick": 3, "perfect": false, "hostile": true}
	var bank := side.weave_sim.charge
	assert_false(bank.reflect(plan, fact))
	fact.perfect = true
	assert_true(bank.reflect(plan, fact))
	rail.layers.volley(rail, gun, RAIL)
	assert_eq(rail.woven.live[0].damage, 20.0)
	assert_true(bank.reflect(plan, fact))
	side.weave_view.note_shot(side, gun, SIDE)
	assert_eq(side.weave_sim._pool[0].damage, 10.0)
	fact.tick += 1
	fact.id += 1
	assert_true(bank.reflect(plan, fact))
	side.weave_view._gap = 0.0
	side.weave_view.note_shot(side, gun, SIDE)
	assert_eq(side.weave_sim._pool[1].damage, 20.0)
