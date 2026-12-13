extends GutTest
## BOS-L5M: the Hive Guardian level 5 mid-boss. Data-only and not wired into a
## stage: two phases (Hive Volley, Overdrive) built from BossFactory, one
## destructible piston limb, and a hull sized like the Clot Colossus.

const BOSS := preload("res://data/bosses/hive_guardian.tres")
const CLOT_COLOSSUS := preload("res://data/bosses/clot_colossus.tres")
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


func test_hive_guardian_builds_from_def() -> void:
	assert_eq(BOSS.id, &"hive_guardian")
	assert_eq(BOSS.display_name, "Hive Guardian")
	assert_eq(BOSS.phases.size(), 2, "the Hive Guardian has two phases")
	assert_eq(BOSS.parts.size(), 1, "one destructible piston limb")
	assert_false(BOSS.sprite_key.is_empty(), "the hull names an art key")
	assert_eq(BOSS.core_sprite_key, "boss_hive_guardian_core", "its own six-frame core strip")

	assert_almost_eq(BOSS.hp, CLOT_COLOSSUS.hp, 4.0, "the core pool matches the Clot Colossus")
	assert_almost_eq(_total_hp(BOSS), _total_hp(GATEKEEPER), 4.0,
			"its full pool is close to the Gatekeeper's")

	assert_eq(BOSS.phases[0].display_name, "Hive Volley")
	assert_eq(BOSS.phases[1].display_name, "Overdrive")
	assert_almost_eq(BOSS.phases[1].starts_below, 0.5, 0.05, "Overdrive starts near half health")

	var volley: PatternDef = BOSS.phases[0].patterns[0]
	assert_eq(volley.id, &"hive_guardian_a")
	assert_eq(volley.shape, PatternDef.Shape.FAN, "the opening pattern fires fans")
	assert_gte(volley.count, 7, "the fan is wide")
	assert_gte(volley.spread_deg, 90.0, "the fan sweeps a wide arc")
	assert_lt(volley.speed, 130.0, "the opening spores drift slowly")
	assert_eq(BOSS.gun_offsets.size(), 2, "two hull guns cover alternating sides")
	assert_lt(BOSS.gun_offsets[0].y, 0.0, "one gun sits high")
	assert_gt(BOSS.gun_offsets[1].y, 0.0, "the other gun sits low")

	var b := _build(BOSS)
	assert_eq(b.entity_id, &"hive_guardian")
	assert_eq(b.def, BOSS)
	assert_almost_eq(b.health().max_hp, BOSS.hp, 0.001)
	assert_not_null(b.get_node("CoreHitbox") as Hitbox, "the core hurtbox is built")


func test_hive_guardian_has_two_phases() -> void:
	var b := _build(BOSS)
	var brain := b.get_component(BossBrain) as BossBrain
	_finish_entrance(b, BOSS)
	assert_eq(brain.phase_index, 0)
	assert_eq(BOSS.phases[0].display_name, "Hive Volley")
	assert_eq(BOSS.phases[0].patterns.size(), 1, "the opening phase only fires the wide fan")
	assert_eq(BOSS.phases[1].patterns.size(), 2, "Overdrive adds aimed bursts")

	b.health().damage(BOSS.hp * 0.5)
	brain.tick(DT, world)
	assert_eq(brain.phase_index, 1)
	assert_eq(BOSS.phases[1].display_name, "Overdrive")
	assert_almost_eq(b.health().fraction(), 0.5, 0.001)
	assert_eq(BOSS.phases[1].patterns[0].id, &"hive_guardian_a", "Overdrive keeps the wide fan")
	assert_eq(BOSS.phases[1].patterns[1].id, &"hive_guardian_b", "Overdrive adds the aimed bursts")
	assert_true(BOSS.phases[1].patterns[1].aimed, "the new burst tracks the player")
	assert_gte(BOSS.phases[1].patterns[1].speed, 200.0, "the aimed bursts are fast")
	assert_gte(BOSS.phases[1].patterns[1].bursts, 2, "the aimed fire comes in bursts")
	assert_lt(BOSS.phases[1].fire_interval, BOSS.phases[0].fire_interval,
			"the second phase fires faster")

	b.health().damage(BOSS.hp * 0.2)
	brain.tick(DT, world)
	assert_eq(brain.phase_index, 1, "two phases: Overdrive stays to the end")


func test_hive_guardian_has_a_destructible_part() -> void:
	var b := _build(BOSS)
	var parts := _parts(b)
	assert_eq(parts.size(), 1, "the factory builds the piston limb")
	var piston := parts[0]
	assert_eq(piston.part_def.id, &"piston_limb")
	assert_not_null(piston.hitbox, "the piston has a hurtbox")
	assert_true(piston.hitbox.is_attached(), "the piston hurtbox joins combat")
	assert_false(piston.part_def.armored, "the piston takes damage")
	assert_true(piston.part_def.exposes_core, "the piston guards the core while alive")
	assert_almost_eq(piston.health().max_hp, piston.part_def.hp, 0.001,
			"the piston uses its own pool")
	assert_gt(piston.health().max_hp, 0.0, "the piston can be destroyed")

	var boss_hp := b.health().hp
	piston.health().damage(piston.part_def.hp)
	assert_true(piston.dead, "the piston dies when its pool empties")
	assert_false(piston.hitbox.is_attached(), "a destroyed piston drops out of combat")
	assert_almost_eq(b.health().hp, boss_hp, 0.001, "piston damage never touches the core pool")
	assert_almost_eq(b.health().fraction(), 1.0, 0.001, "the core is still healthy")

	assert_lt(BOSS.size.x, WARDEN.size.x, "a mid-boss, narrower than the Core Warden")
	assert_gt(BOSS.size.x, GATEKEEPER.size.x, "a hulking build, wider than the Gatekeeper")
