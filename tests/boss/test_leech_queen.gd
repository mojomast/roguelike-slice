extends GutTest
## BOS-10: the Leech Queen mid-boss for the blood level. Data-only, built from
## BossFactory: two phases (Spit, Brood), two destructible brood sacs that fire
## fast aimed bursts, and a bloated hull sized like the Clot Colossus.

const BOSS := preload("res://data/bosses/leech_queen.tres")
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


func test_leech_queen_builds_from_def() -> void:
	assert_eq(BOSS.id, &"leech_queen")
	assert_eq(BOSS.display_name, "Leech Queen")
	assert_eq(BOSS.phases.size(), 2, "the Leech Queen has two phases")
	assert_eq(BOSS.parts.size(), 2, "two destructible brood sacs")
	assert_false(BOSS.sprite_key.is_empty(), "the hull names a sprite key")
	assert_eq(BOSS.core_sprite_key, "boss_core_warden_core", "the shared blood-boss core")

	assert_almost_eq(_total_hp(BOSS), _total_hp(GATEKEEPER), 4.0,
			"its full pool is close to the Gatekeeper's")
	assert_almost_eq(BOSS.hp, GATEKEEPER.hp, 4.0, "the core pool is close to the Gatekeeper's")

	assert_eq(BOSS.phases[0].display_name, "Spit")
	assert_eq(BOSS.phases[1].display_name, "Brood")
	assert_true(BOSS.phases[1].starts_below < 1.0, "Brood comes after the opening phase")

	var spit: PatternDef = BOSS.phases[0].patterns[0]
	assert_eq(spit.id, &"leech_queen_spit")
	assert_eq(spit.shape, PatternDef.Shape.FAN, "Spit fires fans")
	assert_gte(spit.count, 7, "the spray is wide")
	assert_gte(spit.spread_deg, 90.0, "the fan sweeps a wide arc")
	assert_lt(spit.speed, 130.0, "spit drops drift slowly")
	assert_eq(BOSS.gun_offsets.size(), 2, "two hull guns cover alternating sides")
	assert_lt(BOSS.gun_offsets[0].y, 0.0, "one spit gun sits high")
	assert_gt(BOSS.gun_offsets[1].y, 0.0, "the other spit gun sits low")

	var brood: PatternDef = BOSS.parts[0].patterns[0]
	assert_eq(brood.id, &"leech_queen_brood")
	assert_true(brood.aimed, "brood bursts aim at the player")
	assert_gte(brood.speed, 220.0, "brood bursts are fast")
	assert_gte(brood.bursts, 2, "brood fire comes in bursts")
	assert_eq(BOSS.parts[1].patterns[0].id, &"leech_queen_brood", "both sacs fire brood bursts")

	var b := _build(BOSS)
	assert_eq(b.entity_id, &"leech_queen")
	assert_eq(b.def, BOSS)
	assert_almost_eq(b.health().max_hp, BOSS.hp, 0.001)
	assert_not_null(b.get_node("CoreHitbox") as Hitbox, "the core hurtbox is built")

	var parts := _parts(b)
	assert_eq(parts.size(), 2, "the factory builds both brood sacs")
	for part in parts:
		assert_gt(part.health().max_hp, 0.0, "%s has its own pool" % part.part_def.id)
		assert_eq(part.part_def.patterns[0].id, &"leech_queen_brood",
				"%s fires aimed brood bursts" % part.part_def.id)


func test_leech_queen_has_two_phases() -> void:
	var b := _build(BOSS)
	var brain := b.get_component(BossBrain) as BossBrain
	_finish_entrance(b, BOSS)
	assert_eq(brain.phase_index, 0)
	assert_eq(BOSS.phases[0].display_name, "Spit")
	assert_eq(BOSS.phases[0].patterns.size(), 1, "Spit only sprays the wide arc")
	assert_eq(BOSS.phases[1].patterns.size(), 2, "Brood adds aimed bursts")

	b.health().damage(BOSS.hp * 0.5)
	brain.tick(DT, world)
	assert_eq(brain.phase_index, 1)
	assert_eq(BOSS.phases[1].display_name, "Brood")
	assert_almost_eq(b.health().fraction(), 0.5, 0.001)
	assert_eq(BOSS.phases[1].patterns[0].id, &"leech_queen_spit", "Brood keeps the wide spray")
	assert_eq(BOSS.phases[1].patterns[1].id, &"leech_queen_brood", "Brood adds aimed bursts")
	assert_lt(BOSS.phases[1].fire_interval, BOSS.phases[0].fire_interval,
			"the second phase fires faster")

	b.health().damage(BOSS.hp * 0.2)
	brain.tick(DT, world)
	assert_eq(brain.phase_index, 1, "two phases: Brood stays to the end")


func test_leech_queen_parts_are_destructible() -> void:
	var b := _build(BOSS)
	var parts := _parts(b)
	assert_eq(parts.size(), 2, "the factory builds both brood sacs")
	assert_ne(parts[0].part_def.id, parts[1].part_def.id, "the sacs have distinct ids")

	for part in parts:
		assert_not_null(part.hitbox, "%s has a hurtbox" % part.part_def.id)
		assert_true(part.hitbox.is_attached(), "%s hurtbox joins combat" % part.part_def.id)
		assert_false(part.part_def.armored, "%s takes damage" % part.part_def.id)
		assert_almost_eq(part.health().max_hp, part.part_def.hp, 0.001,
				"%s uses its own pool" % part.part_def.id)
		assert_gt(part.health().max_hp, 0.0, "%s can be destroyed" % part.part_def.id)

	var boss_hp := b.health().hp
	var target := parts[0]
	target.health().damage(target.part_def.hp)
	assert_true(target.dead, "%s dies when its pool empties" % target.part_def.id)
	assert_false(target.hitbox.is_attached(), "a dead sac drops out of combat")
	assert_almost_eq(b.health().hp, boss_hp, 0.001, "sac damage never touches the core pool")
	assert_false(parts[1].dead, "the other sac survives")
	assert_almost_eq(b.health().fraction(), 1.0, 0.001, "the core is still healthy")
	assert_lt(BOSS.size.x, WARDEN.size.x, "a mid-boss, narrower than the Core Warden")
	assert_gt(BOSS.size.x, GATEKEEPER.size.x, "a bloated build, wider than the Gatekeeper")
