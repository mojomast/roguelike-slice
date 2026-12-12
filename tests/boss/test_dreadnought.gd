extends GutTest
## BOS-4: the Dreadnought, a long data-only battleship built from BossFactory.
## Three phases (Broadside, Flak, Finale), three destructible turrets, and a
## core that stays shielded until the two exposing turrets are destroyed.

const BOSS := preload("res://data/bosses/dreadnought.tres")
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


func _exposing(parts: Array[BossPart]) -> Array[BossPart]:
	var out: Array[BossPart] = []
	for p in parts:
		if p.part_def.exposes_core:
			out.append(p)
	return out


func _core(b: Entity) -> Hitbox:
	return b.get_node("CoreHitbox") as Hitbox


func _finish_entrance(b: Entity, def: BossDef) -> void:
	var brain := b.get_component(BossBrain) as BossBrain
	var entrance: float = def.phases[0].entrance_time
	for i in int(ceil(entrance / DT)) + 2:
		brain.tick(DT, world)


func test_dreadnought_builds_from_def() -> void:
	assert_eq(BOSS.id, &"dreadnought")
	assert_eq(BOSS.phases.size(), 3, "the Dreadnought has three phases")
	assert_eq(BOSS.parts.size(), 3, "three destructible turret parts")
	assert_almost_eq(BOSS.hp, WARDEN.hp * 1.2, 5.0, "about 1.2x the Core Warden's pool")

	var exposing := 0
	for part: BossPartDef in BOSS.parts:
		if part.exposes_core:
			exposing += 1
	assert_eq(exposing, 2, "two turrets shield the core")

	var b := _build(BOSS)
	assert_eq(b.entity_id, &"dreadnought")
	assert_eq(b.def, BOSS)
	assert_almost_eq(b.health().max_hp, BOSS.hp, 0.001)
	assert_eq(_parts(b).size(), 3, "the factory builds all three turrets")

	var core := _core(b)
	assert_not_null(core, "the core hurtbox is built")
	assert_true(core.armored, "the turrets shield the core until they are shot")

	assert_eq(BOSS.phases[0].patterns[0].id, &"dread_broadside")
	assert_eq(BOSS.phases[1].patterns[0].id, &"dread_flak")
	assert_eq(BOSS.phases[2].patterns[0].id, &"dread_finale")
	assert_true(BOSS.phases[2].starts_below <= 0.3, "Finale waits for the last third")


func test_dreadnought_phases_progress_with_damage() -> void:
	var b := _build(BOSS)
	var brain := b.get_component(BossBrain) as BossBrain
	_finish_entrance(b, BOSS)
	assert_eq(brain.phase_index, 0)
	assert_eq(BOSS.phases[0].display_name, "Broadside")

	b.health().damage(BOSS.hp * 0.35)
	brain.tick(DT, world)
	assert_eq(brain.phase_index, 1)
	assert_eq(BOSS.phases[1].display_name, "Flak")

	b.health().damage(BOSS.hp * 0.4)
	brain.tick(DT, world)
	assert_eq(brain.phase_index, 2)
	assert_eq(BOSS.phases[2].display_name, "Finale")
	assert_almost_eq(b.health().fraction(), 0.25, 0.001)


func test_dreadnought_parts_are_destructible() -> void:
	var b := _build(BOSS)
	_finish_entrance(b, BOSS)
	var core := _core(b)
	var parts := _parts(b)
	assert_true(core.armored, "the live turrets still shield the core")

	var first := parts[0]
	var others: Array[BossPart] = []
	for p in parts:
		if p != first:
			others.append(p)
	var boss_hp := b.health().hp
	var first_hp := first.health().hp
	var other_hp := others[0].health().hp

	world.damage(first.hitbox, 12.0, first.global_position)
	assert_almost_eq(first.health().hp, first_hp - 12.0, 0.001, "the hit turret loses hp")
	assert_almost_eq(others[0].health().hp, other_hp, 0.001, "the other turrets are untouched")
	assert_almost_eq(b.health().hp, boss_hp, 0.001, "part damage never feeds the boss pool")

	for p in _exposing(parts):
		world.damage(p.hitbox, p.health().max_hp + 1.0, p.global_position)
		assert_true(p.health().is_dead, "%s can be destroyed" % p.part_def.id)
	assert_false(core.armored, "destroying both shield turrets opens the core")
	assert_true(core.is_damageable(), "the open core can now be hit")

	var stern: BossPart = null
	for p in parts:
		if not p.part_def.exposes_core:
			stern = p
	assert_not_null(stern, "one turret does not shield the core")
	assert_false(stern.health().is_dead, "the third turret survived the shield collapse")
	world.damage(stern.hitbox, stern.health().max_hp + 1.0, stern.global_position)
	assert_true(stern.health().is_dead, "the third turret is destructible too")
