extends GutTest

const DT := GameWorld.DT
const ROUND := preload("res://data/bullets/enemy_round.tres")

class Pilot:
	extends RefCounted
	var auto_fire := true
	var intent := PlayerIntent.new()
	func read(_ctx: WorldContext, _buy: bool) -> PlayerIntent:
		return intent

var game: GameWorld
var side: WeaponSystem
var rack: WeaponRack
var pilot: Pilot
var mode: RearViewMode
var rail: RailWeapons
var cues: Array[Dictionary] = []
var old_scale: float


func before_each() -> void:
	old_scale = LayerBalance.forced_scale
	LayerBalance.forced_scale = 1.0
	WeaveMods.clear_all()
	pilot = Pilot.new()
	game = add_child_autofree(GameWorld.new())
	game.set_physics_process(false)
	game.setup_run(preload("res://data/power_bar/classic.tres"), RuleSet.new(), 3, pilot)
	var stage := StageDef.new()
	stage.id = &"identity_seams"
	stage.duration = 60.0
	game.begin_sector(stage, game.ctx.rules, SeededRng.new(19), 0)
	rack = WeaponRack.new()
	game.weapon_rack = rack
	side = game.controller.weapons
	side.bind_rack(rack)
	cues.clear()
	EventBus.weapon_audio_requested.connect(_capture)


func _capture(cue: Dictionary) -> void:
	cues.append(cue)


func _count(phase: StringName) -> int:
	var count := 0
	for cue in cues:
		if cue.phase == phase:
			count += 1
	return count


func after_each() -> void:
	EventBus.weapon_audio_requested.disconnect(_capture)
	if rail != null:
		rail.close()
		rail = null
	WeaveMods.clear_all()
	LayerBalance.forced_scale = old_scale


func _rail() -> void:
	mode = add_child_autofree(RearViewMode.new())
	mode.flight = CampaignFlight.new(&"level_1", 7)
	mode.transition.phase = RearTransition.Phase.ACTIVE
	rail = RailWeapons.new()
	mode.weapons = rail
	rail.bind(game, mode)
	rail.step(PlayerIntent.new(), DT)


func _target(hp: float) -> Entity:
	var def := EnemyDef.new()
	def.id = &"seam_target"
	def.hp = hp
	def.hitbox_radius = 16.0
	var enemy := EnemyFactory.build(def, game.player.global_position + Vector2(180, 0))
	game._add_entity(enemy)
	return enemy


func _rail_target(hp: float) -> void:
	var at := mode.player_position + rail.space.direction(mode.player_position) * 4.0
	mode.rail_space.spawn(42, at, Vector3.ZERO, 0.5)
	mode.entity_kinds[42] = &"drone"
	mode.flight.target_hp[42] = hp
	mode.flight.sprites[42] = "drone_a"
	rail.space.refresh()


func _parry(index: int = 0) -> void:
	var id := 901 + index
	mode.rail_space.spawn(id, mode.player_position + Vector3(0, 0, 0.5),
		Vector3(0, 0, -1.0), 0.15)
	mode.entity_kinds[id] = &"obstacle"
	mode.flight.sprites[id] = "shot_reflectable"
	var press := PlayerIntent.new()
	press.parry = true
	mode.flight.steer(mode, press)
	mode.flight.step(mode, index * 31 + 1)
	rail.step(PlayerIntent.new(), DT)
	assert_true(mode.flight.last_reflection.perfect)
	assert_eq(mode._score_total, 100 * (index + 1))


func _mirror() -> void:
	assert_true(rack.current().set_archetype(&"mirror_engine", [&"silver_eventide"]))
	rack.current().set_modifier_picks([{"family": &"trigger", "id": &"on_destruction"}])


func _park(cause: Dictionary) -> Dictionary:
	assert_eq(cause.effect_id, &"mirror_lance")
	var plan: Dictionary = cause.plan
	assert_true(plan.is_read_only())
	assert_eq(plan.slot, 0)
	assert_false(cause.event.payload.has("plan"))
	assert_true(rack.commit_swap(side.fusion, "mirror"))
	assert_eq(rack.active, 1)
	pilot.intent.fire = false
	return plan


func test_real_evolved_side_counter_kills_after_swap_with_launch_ring() -> void:
	_mirror()
	for i in 6:
		game.bullets.spawn(ROUND, game.player.global_position + Vector2(40, 0),
			Vector2.LEFT * 40.0, BulletField.Team.ENEMY)
		pilot.intent.parry = true
		game.step(DT)
		pilot.intent.parry = false
		for tick in 8:
			game.step(DT)
	var pool := game.bullets.pools[BulletField.Team.PLAYER]
	# Let the ordinary reflected round leave the test lane before introducing
	# a victim, so only the evolved counter can own the lethal contact.
	for i in 20:
		game.step(DT)
	var enemy := _target(1.0)
	pilot.intent.fire = true
	game.step(DT)
	var plan := _park(pool.causes[pool.count - 1])
	for i in 45:
		game.step(DT)
		if enemy.dead:
			break
	assert_true(enemy.dead)
	assert_eq(side.weave_sim.live_count, LayerBalance.MAX_VOLLEY)
	assert_same(side.weave_sim._pool[0].composition, plan)
	assert_eq(_count(&"impact"), 1)


func test_real_evolved_rail_counter_kills_after_swap_with_launch_ring() -> void:
	_mirror()
	_rail()
	for index in 6:
		_parry(index)
		var idle := PlayerIntent.new()
		mode.flight.steer(mode, idle)
		for tick in 30:
			mode.flight.step(mode, index * 31 + 2 + tick)
			rail.step(idle, DT)
	_rail_target(1.0)
	pilot.intent.fire = true
	rail.step(pilot.intent, DT)
	assert_eq(rail.bullets.live.size(), 1)
	var plan := _park(rail.bullets.live[0].cause)
	for i in 45:
		rail.step(pilot.intent, DT)
		if mode.flight.kills > 0:
			break
	assert_eq(mode.flight.kills, 1)
	assert_eq(mode.flight.damage_total, 1.0)
	assert_eq(rail.woven.live.size(), LayerBalance.MAX_VOLLEY)
	assert_same(rail.woven.live[0].composition, plan)
	assert_eq(_count(&"impact"), 1)


func test_rail_parry_banks_once_with_reward_and_no_outgoing_capture() -> void:
	rack.current().set_modifier_picks([{"family": &"transformation", "id": &"reflect_to_charge"}])
	_rail()
	_parry()
	assert_eq(rail.archetype.take_incoming().size(), 0)
	pilot.intent.fire = true
	rail.step(pilot.intent, DT)
	assert_almost_eq(float(rail.woven.live[0].damage), 2.0 * rail.main.damage, 0.0001)
	rail.archetype.record_reflection(mode.flight.last_reflection)
	for i in 35:
		rail.step(pilot.intent, DT)
		if rail.woven.live.size() >= 2:
			break
	assert_almost_eq(float(rail.woven.live[1].damage), rail.main.damage, 0.0001)
	assert_eq(mode._score_total, 100)


func test_live_beam_primary_and_named_synergy_facts_are_edges_in_both_views() -> void:
	assert_true(rack.current().set_archetype(&"prismatic_choir"))
	rack.current().primary_id = &"laser"
	rack.current().set_modifier_picks([{"family": &"transformation", "id": &"beam_to_pulses"}])
	rack.current().from_capsules.assign([&"helix", &"burn", &"poison"])
	WeaveMods.load_bank(rack.current())
	pilot.intent.fire = true
	var enemy := _target(100.0)
	for i in 5:
		game.step(DT)
	assert_eq(_count(&"synergy"), 1)
	assert_eq(_count(&"attack"), 0)
	game.step(DT)
	assert_lt(enemy.health().hp, 100.0)
	assert_eq(_count(&"attack"), 1)
	_rail()
	_rail_target(100.0)
	for i in 5:
		rail.step(pilot.intent, DT)
	assert_eq(_count(&"attack"), 1)
	rail.step(pilot.intent, DT)
	assert_lt(float(mode.flight.target_hp[42]), 100.0)
	assert_eq(_count(&"attack"), 2)
	assert_eq(_count(&"synergy"), 1)
	for cue in cues:
		if cue.phase == &"synergy":
			assert_eq(cue.modifier_ids[0], &"combustor")
			assert_eq(cue.archetype_id, &"prismatic_choir")
	assert_eq(_count(&"overdrive"), 0)


func test_native_delayed_launches_retire_with_original_plan_and_one_ring(
		kind: StringName = use_parameters([&"missile", &"ripple"])) -> void:
	rack.current().primary_id = kind
	rack.current().set_modifier_picks([{"family": &"trigger", "id": &"on_destruction"}])
	var enemy := _target(0.1)
	side.weave_view._gap = 5.0
	pilot.intent.fire = true
	game.step(DT)
	var side_plan := side.weave_view.resolved_plan()
	_rail()
	_rail_target(0.1)
	rail.weave_gap = 5.0
	var pool := rail.missiles if kind == &"missile" else rail.ripples
	for i in 65:
		rail.step(pilot.intent, DT)
		if not pool.live.is_empty():
			break
	assert_eq(pool.live.size(), 1)
	var record := pool.live[0]
	var rail_plan: Dictionary = record.launch.plan
	pilot.intent.fire = false
	assert_true(rack.commit_swap(side.fusion, "delayed"))
	for i in 90:
		rail.step(pilot.intent, DT)
		if mode.flight.kills > 0:
			break
	assert_eq(mode.flight.kills, 1)
	assert_eq(rail.woven.live.size(), LayerBalance.MAX_VOLLEY)
	assert_same(rail.woven.live[0].composition, rail_plan)
	assert_true(rail.motion_launch.is_empty())
	rail.close()
	assert_true(record.launch.is_empty())
	assert_true(record.cause.is_empty())
	assert_true(record.composition.is_empty())
	rail = null
	for i in 90:
		game.step(DT)
		if enemy.dead:
			break
	assert_true(enemy.dead)
	assert_eq(side.weave_sim.live_count, LayerBalance.MAX_VOLLEY)
	assert_same(side.weave_sim._pool[0].composition, side_plan)
