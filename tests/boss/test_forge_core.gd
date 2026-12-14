extends GutTest
## BOS-L5E: the Forge Core, the biomech furnace end boss. Data-only, built from
## BossFactory: three phases (Furnace, Pistons, Overheat) that add a slow wide
## volley, aimed bursts and finally a dense sweeping ring, two destructible
## coolant valves, and a pool close to the other end bosses.

const BOSS := preload("res://data/bosses/forge_core.tres")
const HEART := preload("res://data/bosses/heart_of_the_vein.tres")
const DREADNOUGHT := preload("res://data/bosses/dreadnought.tres")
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


func test_forge_core_builds_from_def() -> void:
	assert_eq(BOSS.id, &"forge_core")
	assert_eq(BOSS.display_name, "Forge Core")
	assert_eq(BOSS.phases.size(), 3, "the forge has three phases")
	assert_eq(BOSS.parts.size(), 2, "two destructible coolant valves")

	assert_almost_eq(BOSS.hp, HEART.hp + 40.0, 0.001, "its final-boss pool is 40 above the Heart of the Vein's")
	assert_almost_eq(BOSS.hp, DREADNOUGHT.hp + 36.0, 0.001, "and 36 above the Dreadnought's")
	assert_almost_eq(BOSS.size.x, 368.0, 2.0, "the furnace is about 368 px wide")
	assert_almost_eq(BOSS.size.y, 304.0, 2.0, "the furnace is about 304 px tall")
	assert_eq(BOSS.sprite_key, "boss_forge_core", "the hull names the forge core art key")
	assert_eq(BOSS.core_sprite_key, "boss_forge_core_core", "its own six-frame core strip")
	assert_gt(BOSS.core_radius, 0.0, "the exposed core has a hurtbox")
	assert_false(BOSS.hull_circles.is_empty(), "armoured piston plates ring the core")
	assert_eq(BOSS.hull_circles.size(), 4, "four pistons frame the furnace mouth")

	assert_eq(BOSS.phases[0].display_name, "Furnace")
	assert_eq(BOSS.phases[1].display_name, "Pistons")
	assert_eq(BOSS.phases[2].display_name, "Overheat")
	assert_eq(BOSS.phases[0].patterns[0].id, &"forge_core_a")
	assert_eq(BOSS.phases[1].patterns[0].id, &"forge_core_b")
	assert_eq(BOSS.phases[2].patterns[0].id, &"forge_core_c")
	assert_true(BOSS.phases[1].starts_below < 1.0, "Pistons comes after the opening phase")
	assert_true(BOSS.phases[2].starts_below < BOSS.phases[1].starts_below, "Overheat is the last phase")
	assert_true(BOSS.phases[2].starts_below <= 0.33, "Overheat starts around the last third of hp")
	assert_almost_eq(BOSS.phases[0].fire_interval, 1.3, 0.05, "the opening volley is slow")

	var wide: PatternDef = BOSS.phases[0].patterns[0]
	assert_eq(wide.shape, PatternDef.Shape.FAN, "the forge opens with a fan")
	assert_false(wide.aimed, "the wide volley is fixed, not aimed")
	assert_gt(wide.spread_deg, 60.0, "the fan is wide")
	assert_lt(wide.speed, 180.0, "its slag drifts slowly")
	assert_gte(wide.count, 3, "a full spread of slag")

	var b := _build(BOSS)
	assert_eq(b.entity_id, &"forge_core")
	assert_eq(b.def, BOSS)
	assert_almost_eq(b.health().max_hp, BOSS.hp, 0.001)
	var core := _core(b)
	assert_not_null(core, "the core hurtbox is built")
	assert_false(core.armored, "the coolant valves do not shield the core")
	assert_true(core.is_damageable(), "the exposed furnace core can be hit")

	var parts := _parts(b)
	assert_eq(parts.size(), 2, "the factory builds both coolant valves")
	for part in parts:
		assert_gt(part.health().max_hp, 0.0, "%s has its own pool" % part.part_def.id)
		assert_false(part.part_def.patterns.is_empty(), "%s fires its own shots" % part.part_def.id)
		assert_eq(part.part_def.patterns[0].id, &"forge_core_a",
				"%s vents the wide furnace fan" % part.part_def.id)


func test_forge_core_has_three_phases() -> void:
	var b := _build(BOSS)
	var brain := b.get_component(BossBrain) as BossBrain
	_finish_entrance(b, BOSS)
	assert_eq(brain.phase_index, 0, "the fight opens in Furnace")
	assert_eq(BOSS.phases[0].starts_below, 1.0, "Furnace is the opening phase")
	for phase: BossPhaseDef in BOSS.phases:
		assert_not_null(phase.move, "%s has a movement recipe" % phase.display_name)
		assert_gt(phase.fire_interval, 0.0, "%s fires on a timer" % phase.display_name)
		assert_false(phase.patterns.is_empty(), "%s has a volley" % phase.display_name)

	var aimed: PatternDef = BOSS.phases[1].patterns[0]
	assert_true(aimed.aimed, "Pistons adds aimed bursts")
	assert_gte(aimed.bursts, 2, "each aimed volley comes as a burst")
	assert_gt(aimed.speed, 300.0, "the bursts are fast")
	assert_gte(aimed.count, 3, "a short aimed line")
	assert_eq(BOSS.phases[1].patterns.size(), 2, "Pistons keeps the wide fan")

	var ring: PatternDef = BOSS.phases[2].patterns[0]
	assert_eq(ring.shape, PatternDef.Shape.RING, "Overheat adds a dense ring")
	assert_gte(ring.count, 16, "the ring is dense")
	assert_true(ring.spin_deg > 0.0, "the ring sweeps, so the gaps move")
	assert_eq(BOSS.phases[2].patterns.size(), 3, "Overheat combines all three volleys")

	b.health().damage(BOSS.hp * 0.4)
	brain.tick(DT, world)
	assert_eq(brain.phase_index, 1, "below 66% the pistons kick in")
	assert_eq(BOSS.phases[1].display_name, "Pistons")
	assert_almost_eq(b.health().fraction(), 0.6, 0.001)

	b.health().damage(BOSS.hp * 0.3)
	brain.tick(DT, world)
	assert_eq(brain.phase_index, 2, "below 33% the forge overheats")
	assert_eq(BOSS.phases[2].display_name, "Overheat")
	assert_almost_eq(b.health().fraction(), 0.3, 0.001)

	b.health().damage(BOSS.hp * 0.1)
	brain.tick(DT, world)
	assert_eq(brain.phase_index, 2, "Overheat stays to the end")


func test_forge_core_has_two_destructible_parts() -> void:
	var b := _build(BOSS)
	_finish_entrance(b, BOSS)
	b.position = Vector2(900, 360)
	var parts := _parts(b)
	assert_eq(parts.size(), 2, "two coolant valves")
	assert_eq(parts[0].part_def.id, &"coolant_valve_top")
	assert_eq(parts[1].part_def.id, &"coolant_valve_bottom")

	var valve := parts[0]
	var other := parts[1]
	for i in 180:
		valve.tick(DT, world)
	assert_gt(valve.shots_fired(), 0, "a live valve vents its fan")
	field.clear(BulletField.Team.ENEMY)

	var boss_hp := b.health().hp
	var valve_hp := valve.health().hp
	var other_hp := other.health().hp

	world.damage(other.hitbox, 12.0, other.global_position)
	assert_almost_eq(other.health().hp, other_hp - 12.0, 0.001, "the hit valve loses hp")
	assert_almost_eq(valve.health().hp, valve_hp, 0.001, "the other valve is untouched")
	assert_almost_eq(b.health().hp, boss_hp, 0.001, "part damage never feeds the core pool")

	world.damage(valve.hitbox, valve.health().max_hp + 1.0, valve.global_position)
	assert_true(valve.health().is_dead, "the coolant valve can be destroyed")
	assert_eq(valve.shots_fired(), 0, "its vent is closed")
	for i in 180:
		valve.tick(DT, world)
	assert_eq(field.count(BulletField.Team.ENEMY), 0, "a destroyed valve fires nothing")

	assert_false(other.health().is_dead, "the other valve keeps venting")
	assert_almost_eq(b.health().hp, boss_hp, 0.001, "destroying a part never hurts the core")

	world.damage(other.hitbox, other.health().max_hp + 1.0, other.global_position)
	assert_true(other.health().is_dead, "the second valve is destructible too")
	assert_false(_core(b).armored, "the core stays reachable when the valves die")
	assert_true(_core(b).is_damageable(), "the forge core can still be hit")
