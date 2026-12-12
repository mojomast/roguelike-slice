extends GutTest
## BOS-12: the Aneurysm mid-boss for the blood level. Data-only, built from
## BossFactory: two phases (Drip, Burst), one destructible vessel weak point
## that soaks hits before the core, and a hull sized like the Clot Colossus.

const BOSS := preload("res://data/bosses/aneurysm.tres")
const CLOT := preload("res://data/bosses/clot_colossus.tres")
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


func _build(def: BossDef) -> Entity:
	var b := BossFactory.build(def)
	add_child_autofree(b)
	for hb in b.get_components(Hitbox):
		(hb as Hitbox).attach(combat)
	return b


func _parts(b: Entity) -> Array[BossPart]:
	var out: Array[BossPart] = []
	for c in b.get_children():
		if c is BossPart:
			out.append(c as BossPart)
	return out


func _total_hp(def: BossDef) -> float:
	var total := def.hp
	for part: BossPartDef in def.parts:
		total += part.hp
	return total


func _finish_entrance(b: Entity, def: BossDef) -> void:
	var brain := b.get_component(BossBrain) as BossBrain
	var entrance: float = def.phases[0].entrance_time
	for i in int(ceil(entrance / DT)) + 2:
		brain.tick(DT, world)


func test_aneurysm_builds_from_def() -> void:
	assert_eq(BOSS.id, &"aneurysm")
	assert_eq(BOSS.display_name, "Aneurysm")
	assert_eq(BOSS.phases.size(), 2, "the Aneurysm has two phases")
	assert_eq(BOSS.parts.size(), 1, "one destructible vessel weak point")
	assert_eq(BOSS.sprite_key, "boss_clot_colossus", "placeholder blood-boss hull until boss_aneurysm art lands")
	assert_eq(BOSS.core_sprite_key, "boss_core_warden_core", "the shared blood-boss core")

	assert_almost_eq(_total_hp(BOSS), _total_hp(CLOT), 4.0,
			"its full pool is close to the Clot Colossus")
	assert_almost_eq(BOSS.hp, CLOT.hp, 4.0, "the core pool is close to the Clot Colossus")

	assert_eq(BOSS.phases[0].display_name, "Drip")
	assert_eq(BOSS.phases[1].display_name, "Burst")
	assert_true(BOSS.phases[1].starts_below < 1.0, "Burst comes after the opening phase")

	var drip: PatternDef = BOSS.phases[0].patterns[0]
	assert_eq(drip.id, &"aneurysm_drip")
	assert_eq(drip.shape, PatternDef.Shape.FAN, "drip is a lazy arc")
	assert_true(drip.aimed, "the blobs are aimed at the player")
	assert_gte(drip.count, 3, "a few blobs per drip")
	assert_gte(drip.spread_deg, 60.0, "the arc is lazy but wide")
	assert_lt(drip.speed, 130.0, "drip blobs drift slowly")
	assert_gte(drip.bursts, 2, "each drip drops in bursts")

	var burst: PatternDef = BOSS.phases[1].patterns[1]
	assert_eq(burst.id, &"aneurysm_burst")
	assert_eq(burst.shape, PatternDef.Shape.RING, "Burst pulses a ring")
	assert_gte(burst.count, 8, "the ring is dense")

	assert_eq(BOSS.gun_offsets.size(), 2, "two hull guns cover alternating sides")

	var b := _build(BOSS)
	assert_eq(b.entity_id, &"aneurysm")
	assert_eq(b.def, BOSS)
	assert_almost_eq(b.health().max_hp, BOSS.hp, 0.001)
	assert_not_null(b.get_node("CoreHitbox") as Hitbox, "the core hurtbox is built")

	var parts := _parts(b)
	assert_eq(parts.size(), 1, "the factory builds the vessel weak point")
	assert_gt(parts[0].health().max_hp, 0.0, "the vessel has its own pool")
	assert_eq(parts[0].part_def.patterns[0].id, &"aneurysm_drip", "the vessel drips too")


func test_aneurysm_has_two_phases() -> void:
	var b := _build(BOSS)
	var brain := b.get_component(BossBrain) as BossBrain
	_finish_entrance(b, BOSS)
	assert_eq(brain.phase_index, 0)
	assert_eq(BOSS.phases[0].display_name, "Drip")
	assert_eq(BOSS.phases[0].patterns.size(), 1, "Drip only drops aimed blobs")

	b.health().damage(BOSS.hp * 0.5)
	brain.tick(DT, world)
	assert_eq(brain.phase_index, 1)
	assert_eq(BOSS.phases[1].display_name, "Burst")
	assert_almost_eq(b.health().fraction(), 0.5, 0.001)
	assert_eq(BOSS.phases[1].patterns[0].id, &"aneurysm_drip", "Burst keeps the drip")
	assert_eq(BOSS.phases[1].patterns[1].id, &"aneurysm_burst", "Burst adds the ring")
	assert_lt(BOSS.phases[1].fire_interval, BOSS.phases[0].fire_interval,
			"the second phase fires faster")

	b.health().damage(BOSS.hp * 0.2)
	brain.tick(DT, world)
	assert_eq(brain.phase_index, 1, "two phases: Burst stays to the end")


func test_aneurysm_has_a_destructible_vessel_part() -> void:
	var b := _build(BOSS)
	var parts := _parts(b)
	assert_eq(parts.size(), 1, "the factory builds the vessel weak point")
	var vessel := parts[0]
	assert_eq(vessel.part_def.id, &"vessel_weak_point")
	assert_true(vessel.part_def.exposes_core, "the vessel guards the core")
	assert_not_null(vessel.hitbox, "the vessel has a hurtbox")
	assert_true(vessel.hitbox.is_attached(), "the vessel hurtbox joins combat")
	assert_false(vessel.part_def.armored, "the vessel takes damage")
	assert_almost_eq(vessel.health().max_hp, vessel.part_def.hp, 0.001,
			"the vessel uses its own pool")
	assert_gt(vessel.health().max_hp, 0.0, "the vessel can be destroyed")

	var boss_hp := b.health().hp
	vessel.health().damage(vessel.part_def.hp)
	assert_true(vessel.dead, "the vessel dies when its pool empties")
	assert_false(vessel.hitbox.is_attached(), "a dead vessel drops out of combat")
	assert_almost_eq(b.health().hp, boss_hp, 0.001, "vessel damage never touches the core pool")
	assert_almost_eq(b.health().fraction(), 1.0, 0.001, "the core is still healthy")
