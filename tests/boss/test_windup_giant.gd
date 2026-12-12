extends GutTest
## BOS-L4M: the Windup Giant mid-boss for level 4. Data-only, built from
## BossFactory: two phases (Windup, Overdrive), a slow wide fan that gains
## aimed bursts below half HP, and one destructible gear part.

const BOSS := preload("res://data/bosses/windup_giant.tres")
const CLOT := preload("res://data/bosses/clot_colossus.tres")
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


func test_windup_giant_builds_from_def() -> void:
	assert_eq(BOSS.id, &"windup_giant")
	assert_eq(BOSS.display_name, "Windup Giant")
	assert_eq(BOSS.phases.size(), 2, "the Windup Giant has two phases")
	assert_eq(BOSS.parts.size(), 1, "one destructible gear part")
	assert_eq(BOSS.sprite_key, "boss_core_warden",
			"reuses a contract-documented hull until its own art lands")
	assert_eq(BOSS.core_sprite_key, "boss_core_warden_core", "the shared robot-boss core")

	assert_almost_eq(_total_hp(BOSS), _total_hp(CLOT), 4.0,
			"its full pool is close to the Clot Colossus's")
	assert_almost_eq(BOSS.hp, CLOT.hp, 4.0, "the core pool is close to the Clot Colossus's")
	assert_almost_eq(BOSS.size.x, CLOT.size.x, 1.0, "sized like the other mid-bosses")
	assert_lt(BOSS.size.x, WARDEN.size.x, "a mid-boss, narrower than the Core Warden")
	assert_gt(BOSS.size.x, GATEKEEPER.size.x, "a giant build, wider than the Gatekeeper")

	assert_eq(BOSS.phases[0].display_name, "Windup")
	assert_eq(BOSS.phases[1].display_name, "Overdrive")
	assert_true(BOSS.phases[1].starts_below < 1.0, "Overdrive comes after the opening phase")

	var windup: PatternDef = BOSS.phases[0].patterns[0]
	assert_eq(windup.id, &"windup_giant_a")
	assert_eq(windup.shape, PatternDef.Shape.FAN, "Windup fires fans")
	assert_gte(windup.count, 7, "the windup fan is wide")
	assert_gte(windup.spread_deg, 90.0, "the fan sweeps a wide arc")
	assert_lt(windup.speed, 130.0, "the windup volley drifts slowly")
	assert_false(windup.aimed, "the opening fan does not track the player")
	assert_eq(windup.bullet.id, &"enemy_violet", "the fan fires violet bullets")
	assert_eq(BOSS.gun_offsets.size(), 2, "two hull guns cover alternating sides")
	assert_lt(BOSS.gun_offsets[0].y, 0.0, "one windup gun sits high")
	assert_gt(BOSS.gun_offsets[1].y, 0.0, "the other windup gun sits low")

	var b := _build(BOSS)
	assert_eq(b.entity_id, &"windup_giant")
	assert_eq(b.def, BOSS)
	assert_almost_eq(b.health().max_hp, BOSS.hp, 0.001)
	assert_not_null(b.get_node("CoreHitbox") as Hitbox, "the core hurtbox is built")

	var parts := _parts(b)
	assert_eq(parts.size(), 1, "the factory builds the gear")
	assert_gt(parts[0].health().max_hp, 0.0, "the gear has its own pool")


func test_windup_giant_has_two_phases() -> void:
	assert_almost_eq(BOSS.phases[0].entrance_time, CLOT.phases[0].entrance_time, 0.01,
			"the entrance timing matches the Clot Colossus")
	assert_almost_eq(BOSS.phases[0].retreat_time, CLOT.phases[0].retreat_time, 0.01,
			"the retreat timing matches the Clot Colossus")
	assert_almost_eq(BOSS.phases[0].death_time, CLOT.phases[0].death_time, 0.01,
			"the death timing matches the Clot Colossus")

	var b := _build(BOSS)
	var brain := b.get_component(BossBrain) as BossBrain
	_finish_entrance(b, BOSS)
	assert_eq(brain.phase_index, 0)
	assert_eq(BOSS.phases[0].display_name, "Windup")
	assert_eq(BOSS.phases[0].patterns.size(), 1, "Windup only fires the wide fan")

	b.health().damage(BOSS.hp * 0.5)
	brain.tick(DT, world)
	assert_eq(brain.phase_index, 1)
	assert_eq(BOSS.phases[1].display_name, "Overdrive")
	assert_almost_eq(b.health().fraction(), 0.5, 0.001)
	assert_eq(BOSS.phases[1].patterns.size(), 2, "Overdrive adds aimed bursts")
	assert_eq(BOSS.phases[1].patterns[0].id, &"windup_giant_a", "Overdrive keeps the wide fan")
	assert_eq(BOSS.phases[1].patterns[1].id, &"windup_giant_b", "Overdrive adds aimed bursts")
	assert_lt(BOSS.phases[1].fire_interval, BOSS.phases[0].fire_interval,
			"the second phase fires faster")

	var overdrive: PatternDef = BOSS.phases[1].patterns[1]
	assert_true(overdrive.aimed, "the burst tracks the player")
	assert_gte(overdrive.speed, 220.0, "the burst is fast")
	assert_gte(overdrive.bursts, 2, "the burst comes in volleys")
	assert_eq(overdrive.bullet.id, &"enemy_round", "the burst fires round bullets")

	b.health().damage(BOSS.hp * 0.2)
	brain.tick(DT, world)
	assert_eq(brain.phase_index, 1, "two phases: Overdrive stays to the end")


func test_windup_giant_has_a_destructible_part() -> void:
	var b := _build(BOSS)
	var parts := _parts(b)
	assert_eq(parts.size(), 1, "the factory builds the gear")

	var gear := parts[0]
	assert_eq(gear.part_def.id, &"gear", "the part is the gear")
	assert_eq(gear.part_def.art_key, "enemy_spinner", "the gear reuses the spinning art")
	assert_not_null(gear.hitbox, "the gear has a hurtbox")
	assert_true(gear.hitbox.is_attached(), "the gear hurtbox joins combat")
	assert_false(gear.part_def.armored, "the gear takes damage")
	assert_almost_eq(gear.health().max_hp, gear.part_def.hp, 0.001, "the gear uses its own pool")
	assert_gt(gear.health().max_hp, 0.0, "the gear can be destroyed")

	_finish_entrance(b, BOSS)
	var core := b.get_node("CoreHitbox") as Hitbox
	assert_false(core.armored, "the gear does not guard the core")

	var boss_hp := b.health().hp
	gear.health().damage(gear.part_def.hp)
	assert_true(gear.dead, "the gear dies when its pool empties")
	assert_false(gear.hitbox.is_attached(), "a dead gear drops out of combat")
	assert_almost_eq(b.health().hp, boss_hp, 0.001, "gear damage never touches the core pool")
	assert_almost_eq(b.health().fraction(), 1.0, 0.001, "the core is still healthy")
