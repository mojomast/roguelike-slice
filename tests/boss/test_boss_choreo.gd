extends GutTest
## BOS-2: entrance, retreat and death choreography for a boss.

const BOSS := preload("res://data/bosses/core_warden.tres")
const DT := 1.0 / 60.0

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


func _core_hitbox(b: Entity) -> Hitbox:
	for hb in b.get_components(Hitbox):
		if not (hb as Hitbox).armored:
			return hb as Hitbox
	return null


func test_boss_invulnerable_during_entrance() -> void:
	var b := _boss()
	var brain := b.get_component(BossBrain) as BossBrain
	var core := _core_hitbox(b)
	var entrance := BOSS.phases[0].entrance_time
	assert_gt(entrance, 0.0, "phase 0 carries a default entrance")

	brain.tick(DT, world)
	assert_true(brain.is_entering())
	assert_true(brain.is_invulnerable(), "the boss cannot be hurt while gliding in")
	assert_true(core.armored, "the weak point is armored during the entrance")

	for i in int(ceil(entrance / DT)) + 2:
		brain.tick(DT, world)
	assert_false(brain.is_entering(), "the entrance ends on schedule")
	assert_false(brain.is_invulnerable())
	assert_false(core.armored, "the weak point opens once the boss is in place")


func test_retreat_moves_offscreen_before_free() -> void:
	var b := _boss()
	var brain := b.get_component(BossBrain) as BossBrain
	b.position = Vector2(1000, 360)
	watch_signals(brain)

	brain.begin_retreat(world)
	assert_true(brain.is_retreating())
	assert_false(brain.retreat_done, "the boss does not vanish on the first frame")
	var start_x := b.position.x

	for i in int(ceil(BOSS.phases[0].retreat_time / DT)) + 4:
		brain.tick(DT, world)

	assert_gt(b.position.x, start_x, "the retreat move carries the boss away")
	assert_true(brain.retreat_done)
	assert_gt(b.position.x, world.bounds.end.x, "the boss leaves the screen before freeing")
	assert_false(b.dead, "the retreat does not free the entity instantly")
	assert_signal_emitted(brain, "retreat_finished")


func test_death_chain_emits_multiple_explosions() -> void:
	var b := _boss()
	var brain := b.get_component(BossBrain) as BossBrain
	b.position = Vector2(1000, 360)

	brain.begin_death(world)
	assert_true(brain.is_dying())
	assert_eq(brain.explosions_emitted, 0)

	for i in int(ceil(BOSS.phases[0].death_time / DT)) + 2:
		brain.tick(DT, world)

	assert_true(brain.death_done)
	assert_gt(brain.explosions_emitted, 2, "death is a staged chain, not one pop")
	for id: StringName in BOSS.phases[0].death_vfx_ids:
		assert_true(VFX.has_def(id), "%s is an existing explode VFX" % id)


func test_defeat_signal_after_chain() -> void:
	var b := _boss()
	var brain := b.get_component(BossBrain) as BossBrain
	b.position = Vector2(1000, 360)
	watch_signals(EventBus)

	brain.begin_death(world)
	var half := int(ceil(BOSS.phases[0].death_time * 0.5 / DT))
	for i in half:
		brain.tick(DT, world)
	assert_false(brain.death_done)
	assert_signal_not_emitted(EventBus, "boss_defeated")

	for i in int(ceil(BOSS.phases[0].death_time / DT)) + 2:
		brain.tick(DT, world)

	assert_true(brain.death_done)
	assert_signal_emitted(EventBus, "boss_defeated")
	assert_signal_emit_count(EventBus, "boss_defeated", 1)
