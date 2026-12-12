extends GutTest

const BOSS := preload("res://data/bosses/core_warden.tres")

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


func after_each() -> void:
	field.dispose()
	field.free()
	combat.dispose()


func _boss() -> Entity:
	var b := BossFactory.build(BOSS)
	add_child_autofree(b)
	for hb in b.get_components(Hitbox):
		(hb as Hitbox).attach(combat)
	return b


func test_core_is_damageable_and_hull_is_armored() -> void:
	var b := _boss()
	var armored := 0
	var open := 0
	for hb: Hitbox in b.get_components(Hitbox):
		if hb.armored:
			armored += 1
		else:
			open += 1
	assert_eq(open, 1, "one weak point")
	assert_eq(armored, BOSS.hull_circles.size())


func test_phases_follow_health_and_cancel_bullets() -> void:
	var b := _boss()
	var brain := b.get_component(BossBrain) as BossBrain
	brain.tick(1.0 / 60.0, world)
	assert_eq(brain.phase_index, 0)
	field.spawn(preload("res://data/bullets/enemy_round.tres"), Vector2(600, 300), Vector2.ZERO, BulletField.Team.ENEMY)
	b.health().damage(BOSS.hp * 0.45)
	brain.tick(1.0 / 60.0, world)
	assert_eq(brain.phase_index, 1)
	assert_eq(field.count(BulletField.Team.ENEMY), 0, "phase change clears the screen")
	b.health().damage(BOSS.hp * 0.4)
	brain.tick(1.0 / 60.0, world)
	assert_eq(brain.phase_index, 2)


func test_beam_phase_registers_a_hazard_before_firing() -> void:
	var b := _boss()
	b.position = Vector2(1000, 360)
	var brain := b.get_component(BossBrain) as BossBrain
	b.health().damage(BOSS.hp * 0.45)
	for i in 60 * 5:
		brain.tick(1.0 / 60.0, world)
		if not world.hazards.is_empty():
			break
	assert_false(world.hazards.is_empty(), "telegraphed beam shows up as a hazard for the autopilot")


func test_boss_hull_flashes_softly_on_hits() -> void:
	assert_lt(BOSS.hit_flash, EnemyDef.new().hit_flash, "a constantly hit hull must not white out")
	var s: SkinnedSprite = add_child_autofree(SkinnedSprite.new())
	s.flash(0.08, BOSS.hit_flash)
	assert_almost_eq(float(s.get_instance_shader_parameter(&"flash")), BOSS.hit_flash, 0.001)
	assert_eq(s.flash_amount(), 1.0, "the flash timer (and flash frame) still runs at full")
