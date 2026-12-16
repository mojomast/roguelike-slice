extends GutTest

const DT := GameWorld.DT
const ROUND := preload("res://data/bullets/enemy_round.tres")
const LASER := preload("res://data/weapons/laser.tres")
const SHOT := preload("res://data/weapons/shot.tres")

class Pilot:
	extends RefCounted
	var auto_fire := true
	var intent := PlayerIntent.new()
	func read(_ctx: WorldContext, _buy: bool) -> PlayerIntent:
		return intent

var game: GameWorld
var side: WeaponSystem
var pilot: Pilot
var mode: RearViewMode
var rail: RailWeapons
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
	stage.id = &"modifier_facts"
	stage.duration = 60.0
	game.begin_sector(stage, game.ctx.rules, SeededRng.new(17), 0)
	game.weapon_rack = WeaponRack.new()
	side = game.controller.weapons
	side.bind_rack(game.weapon_rack)


func after_each() -> void:
	if rail != null:
		rail.close()
		rail = null
	WeaveMods.clear_all()
	LayerBalance.forced_scale = old_scale


func _select(id: StringName) -> Dictionary:
	var family := &"trigger" if id == &"on_destruction" else &"transformation"
	game.weapon_rack.current().set_modifier_picks([{"family": family, "id": id}])
	side.weave_view.refresh(side, game.ctx)
	return side.weave_view.resolved_plan(side.weave)


func _rail(hp: float) -> void:
	mode = add_child_autofree(RearViewMode.new())
	mode.flight = CampaignFlight.new(&"level_1", 7)
	mode.transition.phase = RearTransition.Phase.ACTIVE
	rail = RailWeapons.new()
	rail.bind(game, mode)
	var at := mode.player_position + rail.space.direction(mode.player_position) * 4.0
	mode.rail_space.spawn(1, at, Vector3.ZERO, 0.5)
	mode.entity_kinds[1] = &"drone"
	mode.flight.target_hp[1] = hp
	mode.flight.sprites[1] = "drone_a"
	rail.space.refresh()
	rail.origins.assign([mode.player_position])


func _enemy(hp: float) -> Entity:
	var def := EnemyDef.new()
	def.id = &"modifier_target"
	def.hp = hp
	def.hitbox_radius = 12.0
	var enemy := EnemyFactory.build(def, game.player.global_position + Vector2(160, 0))
	game._add_entity(enemy)
	return enemy


func test_real_perfect_parry_keeps_score_and_replaces_counter_with_one_charged_volley() -> void:
	_select(&"reflect_to_charge")
	game.bullets.spawn(ROUND, game.player.global_position + Vector2(40, 0),
		Vector2.LEFT * 40.0, BulletField.Team.ENEMY)
	var before := game.score.score
	pilot.intent.parry = true
	game.step(DT)
	assert_true(game.feel.kit.last_parry.perfect)
	assert_eq(game.score.score - before, int(BulletCancelRules.REASON_VALUES["parry"])
		+ ReflectChain.PERFECT_BONUS_SCORE)
	assert_eq(game.bullets.pools[BulletField.Team.ENEMY].count, 0)
	assert_eq(game.bullets.pools[BulletField.Team.PLAYER].count, 0)
	pilot.intent.parry = false
	pilot.intent.fire = true
	for i in 40:
		game.step(DT)
		if side.weave_sim.live_count >= 2:
			break
	assert_eq(side.weave_sim.live_count, 2)
	assert_almost_eq(side.weave_sim._pool[0].damage, 2.0 * SHOT.damage, 0.0001)
	assert_almost_eq(side.weave_sim._pool[1].damage, SHOT.damage, 0.0001)


func test_real_beam_integrates_six_held_ticks_per_pulse_in_both_spaces() -> void:
	game.weapon_rack.current().primary_id = &"laser"
	_select(&"beam_to_pulses")
	var enemy := _enemy(100.0)
	pilot.intent.fire = true
	for i in 5:
		game.step(DT)
		assert_eq(enemy.health().hp, 100.0)
		assert_eq(side._beam_handles.size(), 0)
	game.step(DT)
	var expected := 100.0 - LASER.damage * DT * 6
	# Side ticks burn after firing, rail before firing. Both owe one burn tick
	# by the time the next rail step completes.
	assert_almost_eq(enemy.health().hp, expected - CombatFeel.BURN_DPS * DT, 0.0001)
	assert_eq(side._beam_handles.size(), 1)
	_rail(100.0)
	for i in 5:
		rail.step(pilot.intent, DT)
		assert_eq(mode.flight.target_hp[1], 100.0)
	rail.step(pilot.intent, DT)
	assert_almost_eq(float(mode.flight.target_hp[1]), expected, 0.0001)
	rail.step(pilot.intent, DT)
	assert_almost_eq(float(mode.flight.target_hp[1]), enemy.health().hp, 0.0001)


func test_projectile_kills_use_parked_launch_after_replacement_in_game_world_and_rail() -> void:
	_select(&"on_destruction")
	var enemy := _enemy(0.1)
	# Only the ordinary projectile can reach the target.
	side.weave_view._gap = 2.0
	pilot.intent.fire = true
	game.step(DT)
	pilot.intent.fire = false
	var plan := side.weave_view.resolved_plan(side.weave)
	var pool := game.bullets.pools[BulletField.Team.PLAYER]
	assert_eq(pool.count, 1)
	assert_same(pool.causes[0].plan, plan)
	assert_true(plan.is_read_only())
	_rail(0.1)
	rail.weave_gap = 2.0
	rail.step(pilot.intent, DT) # Bind the actual native adapter before firing.
	pilot.intent.fire = true
	# A tunnel inherits the cooldown of the side shot just fired.
	for i in 30:
		rail.step(pilot.intent, DT)
		if not rail.bullets.live.is_empty():
			break
	pilot.intent.fire = false
	assert_eq(rail.bullets.live.size(), 1)
	var rail_plan: Dictionary = rail.bullets.live[0].launch.plan
	assert_same(rail.bullets.live[0].cause.plan, rail_plan)
	assert_true(rail_plan.is_read_only())
	assert_eq(rail_plan.slot, 0)
	assert_true(game.weapon_rack.commit_swap(side.fusion, "A"))
	game.weapon_rack.slots[0] = WeaponBuild.new()
	_select(&"reflect_to_charge")
	# Only one perspective owns the executor at a time. Finish the rail
	# contact before unfreezing the side shot, as in a real tunnel.
	for i in 24:
		rail.step(pilot.intent, DT)
		if mode.flight.kills > 0:
			break
	for i in 24:
		game.step(DT)
		if enemy.dead:
			break
	assert_true(enemy.dead)
	assert_eq(mode.flight.kills, 1)
	assert_eq(side.weave_sim.live_count, LayerBalance.MAX_VOLLEY)
	assert_eq(rail.woven.live.size(), LayerBalance.MAX_VOLLEY)
	assert_same(side.weave_sim._pool[0].composition, plan)
	assert_same(rail.woven.live[0].composition, rail_plan)


func test_archetype_damage_requires_accepted_root_and_frozen_launch() -> void:
	var plan := _select(&"on_destruction")
	_select(&"movement_to_energy")
	var enemy := _enemy(1.0)
	var hb := enemy.get_component(Hitbox) as Hitbox
	var event := EffectEvent.new()
	event.damage = 2.0
	enemy.health().invulnerable_time = 1.0
	assert_false(game.damage_archetype(hb, event, plan).accepted)
	assert_eq(side.weave_sim.live_count, 0)
	enemy.health().invulnerable_time = 0.0
	event.generation = 1
	assert_true(game.damage_archetype(hb, event, plan).killed)
	assert_eq(side.weave_sim.live_count, 0)
	event.generation = 0
	var root := _enemy(1.0)
	assert_true(game.damage_archetype(root.get_component(Hitbox), event, plan).killed)
	assert_eq(side.weave_sim.live_count, LayerBalance.MAX_VOLLEY)
	assert_same(side.weave_sim._pool[0].composition, plan)
