extends GutTest
## BOS-9: the Clot Colossus mid-boss for the blood level. Data-only, built
## from BossFactory: two phases (Spray, Globs), two destructible clot sacs that
## fire burst rings, and a hulking hull sized between the mid-bosses and the
## full Core Warden.

const BOSS := preload("res://data/bosses/clot_colossus.tres")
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


func test_clot_colossus_builds_from_def() -> void:
	assert_eq(BOSS.id, &"clot_colossus")
	assert_eq(BOSS.display_name, "Clot Colossus")
	assert_eq(BOSS.phases.size(), 2, "the Clot Colossus has two phases")
	assert_eq(BOSS.parts.size(), 2, "two destructible clot sacs")

	assert_almost_eq(_total_hp(BOSS), _total_hp(GATEKEEPER), 4.0,
			"its full pool is close to the Gatekeeper's")
	assert_almost_eq(BOSS.hp, GATEKEEPER.hp, 4.0, "the core pool is close to the Gatekeeper's")

	assert_eq(BOSS.phases[0].display_name, "Spray")
	assert_eq(BOSS.phases[1].display_name, "Globs")
	assert_true(BOSS.phases[1].starts_below < 1.0, "Globs comes after the opening phase")
	assert_eq(BOSS.phases[0].patterns[0].id, &"clot_spray")
	assert_true(BOSS.phases[1].patterns.is_empty(),
			"the Globs phase fires from the sacs, not the hull guns")

	var spray: PatternDef = BOSS.phases[0].patterns[0]
	assert_eq(spray.shape, PatternDef.Shape.FAN, "Spray fires fans")
	assert_gte(spray.count, 5, "the spray is wide")
	assert_gte(spray.spread_deg, 90.0, "the fan sweeps a wide arc")
	assert_lt(spray.speed, 130.0, "spray drops drift slowly")
	assert_eq(BOSS.gun_offsets.size(), 2, "two hull guns cover alternating sides")
	assert_lt(BOSS.gun_offsets[0].y, 0.0, "one spray gun sits high")
	assert_gt(BOSS.gun_offsets[1].y, 0.0, "the other spray gun sits low")

	var globs: PatternDef = BOSS.parts[0].patterns[0]
	assert_eq(globs.id, &"clot_globs")
	assert_eq(globs.shape, PatternDef.Shape.RING, "Globs burst into rings")
	assert_eq(globs.count, 6, "each glob bursts into a six-bullet ring")
	assert_gte(globs.bullet.radius, 8.0, "the glob bullets are big")
	assert_lt(globs.speed, 110.0, "the globs are slow")
	assert_eq(BOSS.parts[1].patterns[0].id, &"clot_globs", "both sacs lob globs")

	var b := _build(BOSS)
	assert_eq(b.entity_id, &"clot_colossus")
	assert_eq(b.def, BOSS)
	assert_almost_eq(b.health().max_hp, BOSS.hp, 0.001)
	assert_not_null(b.get_node("CoreHitbox") as Hitbox, "the core hurtbox is built")

	var parts := _parts(b)
	assert_eq(parts.size(), 2, "the factory builds both clot sacs")
	for part in parts:
		assert_gt(part.health().max_hp, 0.0, "%s has its own pool" % part.part_def.id)
		assert_eq(part.part_def.patterns[0].id, &"clot_globs", "%s lobs globs" % part.part_def.id)


func test_clot_colossus_phases_progress_with_damage() -> void:
	var b := _build(BOSS)
	var brain := b.get_component(BossBrain) as BossBrain
	_finish_entrance(b, BOSS)
	assert_eq(brain.phase_index, 0)
	assert_eq(BOSS.phases[0].display_name, "Spray")

	b.health().damage(BOSS.hp * 0.5)
	brain.tick(DT, world)
	assert_eq(brain.phase_index, 1)
	assert_eq(BOSS.phases[1].display_name, "Globs")
	assert_almost_eq(b.health().fraction(), 0.5, 0.001)

	b.health().damage(BOSS.hp * 0.2)
	brain.tick(DT, world)
	assert_eq(brain.phase_index, 1, "two phases: Globs stays to the end")


func test_clot_colossus_is_mid_boss_sized() -> void:
	assert_almost_eq(BOSS.size.x, 256.0, 2.0, "the hull is about 256 px wide")
	assert_almost_eq(BOSS.size.y, 224.0, 2.0, "the hull is about 224 px tall")
	assert_lt(BOSS.size.x, WARDEN.size.x, "narrower than the full Core Warden")
	assert_lt(BOSS.size.x * BOSS.size.y, WARDEN.size.x * WARDEN.size.y,
			"smaller footprint than the full Core Warden")
	assert_gt(BOSS.size.x, GATEKEEPER.size.x, "a hulking build, wider than the Gatekeeper")
	assert_gt(BOSS.size.y, GATEKEEPER.size.y, "taller than the Gatekeeper")
	assert_gt(BOSS.core_radius, 0.0, "the weak point has a hurtbox")
