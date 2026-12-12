extends GutTest
## BOS-11: the Plaque Titan mid-boss for the blood level. Data-only, built from
## BossFactory: two phases (Shards, Slam), one destructible armour plate that
## guards the core, and a hulking calcified-artery hull.

const BOSS := preload("res://data/bosses/plaque_titan.tres")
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


func test_plaque_titan_builds_from_def() -> void:
	assert_eq(BOSS.id, &"plaque_titan")
	assert_eq(BOSS.display_name, "Plaque Titan")
	assert_eq(BOSS.phases.size(), 2, "the Plaque Titan has two phases")
	assert_eq(BOSS.parts.size(), 1, "one destructible armour plate")
	assert_eq(BOSS.sprite_key, "boss_clot_colossus",
			"reuses a contract-documented hull until its own art lands")
	assert_eq(BOSS.core_sprite_key, "boss_core_warden_core", "the shared blood-boss core")

	assert_almost_eq(_total_hp(BOSS), _total_hp(GATEKEEPER), 4.0,
			"its full pool is close to the Gatekeeper's")
	assert_almost_eq(BOSS.hp, GATEKEEPER.hp, 4.0, "the core pool is close to the Gatekeeper's")
	assert_lt(BOSS.size.x, WARDEN.size.x, "a mid-boss, narrower than the Core Warden")

	assert_eq(BOSS.phases[0].display_name, "Shards")
	assert_eq(BOSS.phases[1].display_name, "Slam")
	assert_true(BOSS.phases[1].starts_below < 1.0, "Slam comes after the opening phase")

	var shards: PatternDef = BOSS.phases[0].patterns[0]
	assert_eq(shards.id, &"plaque_titan_shards")
	assert_eq(shards.shape, PatternDef.Shape.FAN, "Shards fires fans")
	assert_gte(shards.count, 7, "the shard fan is wide")
	assert_gte(shards.spread_deg, 90.0, "the fan sweeps a wide arc")
	assert_lt(shards.speed, 130.0, "shards drift slowly")
	assert_eq(shards.bullet.id, &"enemy_needle", "the fan fires shard bullets")
	assert_eq(BOSS.gun_offsets.size(), 2, "two hull guns cover alternating sides")
	assert_lt(BOSS.gun_offsets[0].y, 0.0, "one shard gun sits high")
	assert_gt(BOSS.gun_offsets[1].y, 0.0, "the other shard gun sits low")

	var slam: PatternDef = BOSS.phases[1].patterns[1]
	assert_eq(slam.id, &"plaque_titan_slam")
	assert_eq(slam.shape, PatternDef.Shape.FAN, "Slam fires a volley")
	assert_true(slam.aimed, "the slam volley aims at the player")
	assert_gte(slam.speed, 220.0, "slam bullets are heavy and fast")
	assert_gte(slam.bullet.radius, 8.0, "the slam bullets are heavy")
	assert_gte(slam.bursts, 2, "slam fire comes in bursts")

	var b := _build(BOSS)
	assert_eq(b.entity_id, &"plaque_titan")
	assert_eq(b.def, BOSS)
	assert_almost_eq(b.health().max_hp, BOSS.hp, 0.001)
	assert_not_null(b.get_node("CoreHitbox") as Hitbox, "the core hurtbox is built")

	var parts := _parts(b)
	assert_eq(parts.size(), 1, "the factory builds the armour plate")
	assert_gt(parts[0].health().max_hp, 0.0, "the plate has its own pool")
	assert_true(parts[0].part_def.exposes_core, "the plate guards the core")


func test_plaque_titan_has_two_phases() -> void:
	var b := _build(BOSS)
	var brain := b.get_component(BossBrain) as BossBrain
	_finish_entrance(b, BOSS)
	assert_eq(brain.phase_index, 0)
	assert_eq(BOSS.phases[0].display_name, "Shards")
	assert_eq(BOSS.phases[0].patterns.size(), 1, "Shards only fires the wide shard fans")

	b.health().damage(BOSS.hp * 0.5)
	brain.tick(DT, world)
	assert_eq(brain.phase_index, 1)
	assert_eq(BOSS.phases[1].display_name, "Slam")
	assert_almost_eq(b.health().fraction(), 0.5, 0.001)
	assert_eq(BOSS.phases[1].patterns.size(), 2, "Slam adds the heavy aimed volley")
	assert_eq(BOSS.phases[1].patterns[0].id, &"plaque_titan_shards", "Slam keeps the shard fans")
	assert_eq(BOSS.phases[1].patterns[1].id, &"plaque_titan_slam", "Slam adds the aimed volley")
	assert_lt(BOSS.phases[1].fire_interval, BOSS.phases[0].fire_interval,
			"the second phase fires faster")

	b.health().damage(BOSS.hp * 0.2)
	brain.tick(DT, world)
	assert_eq(brain.phase_index, 1, "two phases: Slam stays to the end")


func test_plaque_titan_has_a_destructible_armour_part() -> void:
	var b := _build(BOSS)
	var parts := _parts(b)
	assert_eq(parts.size(), 1, "the factory builds the armour plate")

	var plate := parts[0]
	var core := b.get_node("CoreHitbox") as Hitbox
	assert_not_null(plate.hitbox, "the plate has a hurtbox")
	assert_true(plate.hitbox.is_attached(), "the plate hurtbox joins combat")
	assert_false(plate.part_def.armored, "the plate takes damage")
	assert_almost_eq(plate.health().max_hp, plate.part_def.hp, 0.001,
			"the plate uses its own pool")
	assert_gt(plate.health().max_hp, 0.0, "the plate can be destroyed")
	assert_true(core.armored, "the plate guards the core")

	_finish_entrance(b, BOSS)
	assert_true(core.armored, "the core stays armoured while the plate lives")

	var boss_hp := b.health().hp
	plate.health().damage(plate.part_def.hp)
	assert_true(plate.dead, "the plate dies when its pool empties")
	assert_false(plate.hitbox.is_attached(), "a dead plate drops out of combat")
	assert_almost_eq(b.health().hp, boss_hp, 0.001, "plate damage never touches the core pool")
	assert_false(core.armored, "the core opens once the plate is gone")
