extends GutTest
## BOS-6: the Hive Mother mid-boss. Data-only, built from BossFactory: two
## phases (Spores, Lash), two destructible egg sacs that fire aimed shots,
## and a hull sized between the Gatekeeper and the full bosses.

const BOSS := preload("res://data/bosses/hive_mother.tres")
const GATEKEEPER := preload("res://data/bosses/gatekeeper.tres")
const WARDEN := preload("res://data/bosses/core_warden.tres")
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


func test_hive_mother_builds_from_def() -> void:
	assert_eq(BOSS.id, &"hive_mother")
	assert_eq(BOSS.display_name, "Hive Mother")
	assert_eq(BOSS.phases.size(), 2, "the Hive Mother has two phases")
	assert_eq(BOSS.parts.size(), 2, "two destructible egg sacs")

	assert_almost_eq(_total_hp(BOSS), _total_hp(GATEKEEPER), 8.0,
			"its full pool is close to the Gatekeeper's")
	assert_almost_eq(BOSS.hp, GATEKEEPER.hp, 8.0, "the core pool is close to the Gatekeeper's")

	assert_eq(BOSS.phases[0].display_name, "Spores")
	assert_eq(BOSS.phases[1].display_name, "Lash")
	assert_eq(BOSS.phases[0].patterns[0].id, &"hive_spores")
	assert_eq(BOSS.phases[1].patterns[0].id, &"hive_lash")
	assert_eq(BOSS.phases[1].patterns[1].id, &"boss_spiral",
			"Lash alternates its aimed lines with a short spiral")
	assert_true(BOSS.phases[1].starts_below < 1.0, "Lash comes after the opening phase")

	var spores: PatternDef = BOSS.phases[0].patterns[0]
	assert_eq(spores.shape, PatternDef.Shape.RING, "Spores fire in rings")
	assert_true(spores.spin_deg > 0.0, "each ring is offset, leaving gaps")
	assert_lt(spores.speed, 120.0, "spore rings drift slowly")
	var lash: PatternDef = BOSS.phases[1].patterns[0]
	assert_true(lash.aimed, "Lash aims at the player")
	assert_eq(lash.count, 3, "Lash is a three-way line")
	assert_gt(lash.speed, 300.0, "Lash shots are fast")

	var b := _build(BOSS)
	assert_eq(b.entity_id, &"hive_mother")
	assert_eq(b.def, BOSS)
	assert_almost_eq(b.health().max_hp, BOSS.hp, 0.001)
	assert_not_null(b.get_node("CoreHitbox") as Hitbox, "the core hurtbox is built")

	var parts := _parts(b)
	assert_eq(parts.size(), 2, "the factory builds both egg sacs")
	for part in parts:
		assert_gt(part.health().max_hp, 0.0, "%s has its own pool" % part.part_def.id)
		assert_false(part.part_def.patterns.is_empty(), "%s fires its own shots" % part.part_def.id)
		assert_true(part.part_def.patterns[0].aimed, "%s aims its shots" % part.part_def.id)


func test_hive_mother_phases_progress_with_damage() -> void:
	var b := _build(BOSS)
	var brain := b.get_component(BossBrain) as BossBrain
	_finish_entrance(b, BOSS)
	assert_eq(brain.phase_index, 0)
	assert_eq(BOSS.phases[0].display_name, "Spores")

	b.health().damage(BOSS.hp * 0.55)
	brain.tick(DT, world)
	assert_eq(brain.phase_index, 1)
	assert_eq(BOSS.phases[1].display_name, "Lash")
	assert_almost_eq(b.health().fraction(), 0.45, 0.001)

	b.health().damage(BOSS.hp * 0.2)
	brain.tick(DT, world)
	assert_eq(brain.phase_index, 1, "two phases: Lash stays to the end")


func test_hive_mother_is_mid_boss_sized() -> void:
	assert_almost_eq(BOSS.size.x, 288.0, 2.0, "the hull is about 288 px wide")
	assert_almost_eq(BOSS.size.y, 224.0, 2.0, "the hull is about 224 px tall")
	assert_lt(BOSS.size.x, WARDEN.size.x, "narrower than the full Core Warden")
	assert_lt(BOSS.size.x * BOSS.size.y, WARDEN.size.x * WARDEN.size.y,
			"smaller footprint than the full Core Warden")
	assert_gt(BOSS.size.x, GATEKEEPER.size.x, "a little wider than the Gatekeeper")
	assert_gt(BOSS.size.y, GATEKEEPER.size.y, "a little taller than the Gatekeeper")
	assert_gt(BOSS.core_radius, 0.0, "the weak point has a hurtbox")
