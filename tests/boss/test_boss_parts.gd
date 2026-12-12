extends GutTest
## BOS-1: the Twin Lattice's destructible parts and the unchanged wardens.

const BOSS := preload("res://data/bosses/twin_lattice.tres")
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


func _core(b: Entity) -> Hitbox:
	return b.get_node("CoreHitbox") as Hitbox


func _finish_entrance(b: Entity, def: BossDef) -> void:
	var brain := b.get_component(BossBrain) as BossBrain
	var entrance: float = def.phases[0].entrance_time
	for i in int(ceil(entrance / DT)) + 2:
		brain.tick(DT, world)


func test_part_takes_damage_independently() -> void:
	var b := _build(BOSS)
	var parts := _parts(b)
	assert_eq(parts.size(), 2, "the Twin Lattice mounts two destructible arms")
	var arm := parts[0]
	var other := parts[1]
	var boss_hp := b.health().hp
	var arm_hp := arm.health().hp
	var other_hp := other.health().hp

	world.damage(arm.hitbox, 12.0, arm.global_position)

	assert_almost_eq(arm.health().hp, arm_hp - 12.0, 0.001, "the hit arm loses hp")
	assert_almost_eq(other.health().hp, other_hp, 0.001, "the other arm is untouched")
	assert_almost_eq(b.health().hp, boss_hp, 0.001, "part damage never feeds the hull/core pool")


func test_core_armored_until_exposing_parts_die() -> void:
	var b := _build(BOSS)
	_finish_entrance(b, BOSS)
	var core := _core(b)
	var parts := _parts(b)
	assert_true(core.armored, "the core is armoured while both exposing arms live")

	world.damage(parts[0].hitbox, parts[0].health().max_hp + 1.0, parts[0].global_position)
	assert_true(parts[0].health().is_dead, "the arm died")
	assert_true(core.armored, "one live exposing part still shields the core")

	world.damage(parts[1].hitbox, parts[1].health().max_hp + 1.0, parts[1].global_position)
	assert_true(parts[1].health().is_dead, "the last arm died")
	assert_false(core.armored, "the core opens once every exposing part is gone")
	assert_true(core.is_damageable(), "the open core can now be hit")


func test_destroyed_part_stops_firing() -> void:
	var b := _build(BOSS)
	b.position = Vector2(900, 360)
	var part := _parts(b)[0]
	for i in 150:
		part.tick(DT, world)
	assert_gt(part.shots_fired(), 0, "a live part fires its own pattern")
	field.clear(BulletField.Team.ENEMY)

	world.damage(part.hitbox, part.health().max_hp + 1.0, part.global_position)
	assert_true(part.health().is_dead)

	for i in 180:
		part.tick(DT, world)
	assert_eq(field.count(BulletField.Team.ENEMY), 0, "a destroyed part fires nothing")
	assert_eq(part.shots_fired(), 0, "its guns are gone")


func test_core_warden_unchanged() -> void:
	assert_true(WARDEN.parts.is_empty(), "the Core Warden ships with no parts")
	var b := _build(WARDEN)
	assert_eq(_parts(b).size(), 0, "no part entities are built")

	var core := _core(b)
	assert_false(core.armored, "the warden core starts open")
	var armored := 0
	var open := 0
	for hb in b.get_components(Hitbox):
		if (hb as Hitbox).armored:
			armored += 1
		else:
			open += 1
	assert_eq(open, 1, "one weak point")
	assert_eq(armored, WARDEN.hull_circles.size(), "the hull plates still block shots")

	var brain := b.get_component(BossBrain) as BossBrain
	brain.tick(DT, world)
	assert_true(brain.is_entering(), "the entrance still runs")
	assert_true(core.armored, "the entrance still shields the core")
	_finish_entrance(b, WARDEN)
	assert_false(core.armored, "the warden core opens after the entrance")

	var hp := b.health().hp
	world.damage(core, 10.0, core.global_position)
	assert_almost_eq(b.health().hp, hp - 10.0, 0.001, "the core still drains the hull pool")
