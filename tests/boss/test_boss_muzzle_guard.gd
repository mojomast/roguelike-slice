extends GutTest
## LIVE-BOSSES: the muzzle guard lives in Emitter._fire_volley, so a volley that
## comes due with the player point-blank at the muzzle is skipped on the very
## first close tick, whatever order the owner ticks in, and for manual volleys
## that ignore `enabled`.

const DT := 1.0 / 60.0
const PATTERN := preload("res://data/patterns/boss_stream.tres")

var combat: CombatSpace
var field: BulletField
var world: WorldContext


func before_each() -> void:
	combat = CombatSpace.new()
	field = BulletField.new()
	field.setup(combat)
	world = WorldContext.new()
	world.bullets = field
	world.combat = combat
	world.player_alive = true
	world.player_pos = Vector2(100, 360)


func after_each() -> void:
	field.dispose()
	field.free()
	combat.dispose()


func _emitter(radius: float) -> Emitter:
	var em := Emitter.new()
	em.patterns = [PATTERN] as Array[PatternDef]
	em.interval = 1.0
	em.initial_delay = 0.0
	em.muzzle_guard_radius = radius
	em.position = Vector2(800, 360)
	add_child_autofree(em)
	return em


func test_emitter_skips_the_volley_on_the_first_close_tick() -> void:
	var em := _emitter(120.0)
	world.player_pos = em.global_position + Vector2(60, 0)
	em.tick(DT, world)
	assert_eq(em.shots_fired, 0, "no shot fires on the first tick the player is close")
	assert_eq(em.volleys_held, 1, "the due volley was held, not queued")
	assert_eq(field.count(BulletField.Team.ENEMY), 0, "no bullets spawned on the player")


func test_emitter_resumes_after_the_player_leaves() -> void:
	var em := _emitter(120.0)
	world.player_pos = em.global_position
	em.tick(DT, world)
	world.player_pos = Vector2(100, 360)
	for i in 150:
		em.tick(DT, world)
	assert_gt(em.shots_fired, 0, "the gun fires again once the player backs off")


func test_radius_zero_never_holds() -> void:
	var em := _emitter(0.0)
	world.player_pos = em.global_position
	em.tick(DT, world)
	assert_eq(em.volleys_held, 0)
	assert_eq(em.shots_fired, 1)


func _boss_at_stop(def: BossDef) -> Entity:
	var b := BossFactory.build(def)
	add_child_autofree(b)
	b.position = Vector2(def.phases[0].move.stop_x, def.enter_from.y)
	return b


func test_boss_guns_and_parts_carry_the_def_radius() -> void:
	var def := load("res://data/bosses/gatekeeper.tres") as BossDef
	var b := _boss_at_stop(def)
	var brain := b.get_component(BossBrain) as BossBrain
	for gun in brain.emitters():
		assert_eq(gun.muzzle_guard_radius, def.muzzle_safe_radius)
	var part := b.get_node("Part_gate_top") as BossPart
	assert_eq((part.get_node("Gun") as Emitter).muzzle_guard_radius, def.muzzle_safe_radius)


func test_brain_ticks_last_so_the_guard_cannot_depend_on_it() -> void:
	var def := load("res://data/bosses/gatekeeper.tres") as BossDef
	var b := _boss_at_stop(def)
	assert_true(b.get_child(b.get_child_count() - 1) is BossBrain, "the brain is the last ticker")


func test_manual_typing_volley_is_held_point_blank() -> void:
	var def := load("res://data/bosses/gatekeeper.tres") as BossDef
	var b := _boss_at_stop(def)
	var brain := b.get_component(BossBrain) as BossBrain
	var gun := brain.emitters()[0]
	world.player_pos = gun.global_position
	brain.set_typing_hold(true)
	var before := gun.shots_fired
	assert_true(brain.fire_pattern(PATTERN, world))
	assert_eq(gun.shots_fired, before, "a manual volley ignores `enabled` but not the guard")
	assert_gt(gun.volleys_held, 0)


func test_boss_fires_normally_when_the_player_is_far() -> void:
	var def := load("res://data/bosses/gatekeeper.tres") as BossDef
	var b := _boss_at_stop(def)
	var brain := b.get_component(BossBrain) as BossBrain
	for i in int(ceil((def.phases[0].entrance_time + 4.0) / DT)):
		b.tick(DT, world)
	var shots := 0
	for gun in brain.emitters():
		shots += gun.shots_fired
	assert_gt(shots, 0, "a far player still gets shot at")
