extends GutTest
## BOS-L4E: the Ink Tyrant, the toon level's end boss. Data-only, built from
## BossFactory: three phases (Ink Wash, Brush Burst, Overpaint), two
## destructible paint-cannon parts that fire aimed bursts, and a towering ink
## blot close to the Heart of the Vein in size and HP.

const BOSS := preload("res://data/bosses/ink_tyrant.tres")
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


func test_ink_tyrant_builds_from_def() -> void:
	assert_eq(BOSS.id, &"ink_tyrant")
	assert_eq(BOSS.display_name, "Ink Tyrant")
	assert_eq(BOSS.phases.size(), 3, "the tyrant has three phases")
	assert_eq(BOSS.parts.size(), 2, "two destructible paint cannons")
	assert_almost_eq(BOSS.hp, HEART.hp, 8.0, "its pool is close to the Heart of the Vein's")
	assert_almost_eq(BOSS.hp, DREADNOUGHT.hp, 8.0, "and still near the Dreadnought's")
	assert_almost_eq(BOSS.size.x, 352.0, 2.0, "the tyrant is about 352 px wide")
	assert_almost_eq(BOSS.size.y, 320.0, 2.0, "the tyrant is about 320 px tall")

	# The intended hull key is boss_ink_tyrant; ART-BOS-L4E adds it to the asset
	# contract. Until then the closest documented large boss key is the
	# placeholder, as BOS-8 did for the Heart of the Vein.
	assert_eq(BOSS.sprite_key, "boss_overseer", "placeholder hull until ART-BOS-L4E ships boss_ink_tyrant")
	assert_eq(BOSS.core_sprite_key, "boss_core_warden_core", "the shared glowing core")
	assert_gt(BOSS.core_radius, 0.0, "the weak point has a hurtbox")
	assert_false(BOSS.hull_circles.is_empty(), "armoured ink lobes ring the core")

	assert_eq(BOSS.phases[0].display_name, "Ink Wash")
	assert_eq(BOSS.phases[1].display_name, "Brush Burst")
	assert_eq(BOSS.phases[2].display_name, "Overpaint")
	assert_eq(BOSS.phases[0].patterns[0].id, &"ink_tyrant_a")
	assert_eq(BOSS.phases[1].patterns[1].id, &"ink_tyrant_b")
	assert_eq(BOSS.phases[2].patterns[2].id, &"ink_tyrant_c")
	assert_true(BOSS.phases[1].starts_below < 1.0, "Brush Burst comes after the opening phase")
	assert_true(BOSS.phases[2].starts_below < BOSS.phases[1].starts_below, "Overpaint is the last phase")
	assert_almost_eq(BOSS.phases[1].starts_below, 0.66, 0.001, "Brush Burst starts below about 66% hp")
	assert_true(BOSS.phases[2].starts_below <= 0.33, "Overpaint starts below about 33% hp")
	assert_almost_eq(BOSS.phases[0].fire_interval, 1.2, 0.05, "one slow wide wash every 1.2 s")

	var wash: PatternDef = BOSS.phases[0].patterns[0]
	assert_eq(wash.shape, PatternDef.Shape.FAN, "Ink Wash sprays a fan of ink")
	assert_false(wash.aimed, "the wash is not aimed")
	assert_gte(wash.count, 8, "a full wide fan")
	assert_gt(wash.spread_deg, 70.0, "the fan is wide")
	assert_lt(wash.speed, 160.0, "the ink blobs drift slowly")

	var burst: PatternDef = BOSS.phases[1].patterns[1]
	assert_true(burst.aimed, "Brush Burst aims at the player")
	assert_eq(burst.count, 3, "each burst is a three-bullet line")
	assert_gt(burst.speed, 300.0, "the burst is fast")
	assert_gte(burst.bursts, 2, "it fires more than once per trigger")

	var overpaint: PatternDef = BOSS.phases[2].patterns[2]
	assert_eq(overpaint.shape, PatternDef.Shape.RING, "Overpaint throws a dense ring")
	assert_gte(overpaint.count, 16, "the ring is dense")
	assert_gt(overpaint.spin_deg, 0.0, "each ring sweeps, so the gaps move")

	var b := _build(BOSS)
	assert_eq(b.entity_id, &"ink_tyrant")
	assert_eq(b.def, BOSS)
	assert_almost_eq(b.health().max_hp, BOSS.hp, 0.001)
	var core := _core(b)
	assert_not_null(core, "the core hurtbox is built")
	assert_false(core.armored, "the paint cannons do not shield the core")


func test_ink_tyrant_has_three_phases() -> void:
	var b := _build(BOSS)
	var brain := b.get_component(BossBrain) as BossBrain
	_finish_entrance(b, BOSS)
	assert_eq(brain.phase_index, 0)
	assert_eq(BOSS.phases[0].display_name, "Ink Wash")
	for phase: BossPhaseDef in BOSS.phases:
		assert_not_null(phase.move, "%s has a movement recipe" % phase.display_name)
		assert_gt(phase.fire_interval, 0.0, "%s fires on a timer" % phase.display_name)
	assert_eq(BOSS.phases[0].patterns.size(), 1, "Ink Wash starts with one pattern")
	assert_eq(BOSS.phases[1].patterns.size(), 2, "Brush Burst adds the aimed bursts")
	assert_eq(BOSS.phases[2].patterns.size(), 3, "Overpaint adds the dense ring")
	assert_eq(BOSS.phases[1].patterns[0].id, &"ink_tyrant_a", "Brush Burst keeps the wide wash")
	assert_eq(BOSS.phases[2].patterns[0].id, &"ink_tyrant_a", "Overpaint keeps the wide wash")
	assert_eq(BOSS.phases[2].patterns[1].id, &"ink_tyrant_b", "Overpaint keeps the aimed bursts")

	b.health().damage(BOSS.hp * 0.4)
	brain.tick(DT, world)
	assert_eq(brain.phase_index, 1)
	assert_eq(BOSS.phases[1].display_name, "Brush Burst")
	assert_almost_eq(b.health().fraction(), 0.6, 0.001)

	b.health().damage(BOSS.hp * 0.35)
	brain.tick(DT, world)
	assert_eq(brain.phase_index, 2)
	assert_eq(BOSS.phases[2].display_name, "Overpaint")
	assert_almost_eq(b.health().fraction(), 0.25, 0.001)

	b.health().damage(BOSS.hp * 0.1)
	brain.tick(DT, world)
	assert_eq(brain.phase_index, 2, "Overpaint stays to the end")


func test_ink_tyrant_has_two_destructible_parts() -> void:
	var b := _build(BOSS)
	_finish_entrance(b, BOSS)
	b.position = Vector2(900, 360)
	var parts := _parts(b)
	assert_eq(parts.size(), 2, "two paint cannons")
	assert_eq(parts[0].part_def.id, &"paint_cannon_top")
	assert_eq(parts[1].part_def.id, &"paint_cannon_bottom")

	var first := parts[0]
	var other := parts[1]
	var boss_hp := b.health().hp
	var first_hp := first.health().hp
	var other_hp := other.health().hp

	for part in parts:
		assert_gt(part.health().max_hp, 0.0, "%s has its own pool" % part.part_def.id)
		assert_false(part.part_def.patterns.is_empty(), "%s fires its own shots" % part.part_def.id)
		assert_true(part.part_def.patterns[0].aimed, "%s aims its burst" % part.part_def.id)
		assert_eq(part.part_def.patterns[0].count, 3, "%s bursts three bullets" % part.part_def.id)

	world.damage(first.hitbox, 12.0, first.global_position)
	assert_almost_eq(first.health().hp, first_hp - 12.0, 0.001, "the hit cannon loses hp")
	assert_almost_eq(other.health().hp, other_hp, 0.001, "the other cannon is untouched")
	assert_almost_eq(b.health().hp, boss_hp, 0.001, "part damage never feeds the tyrant's pool")

	for i in 240:
		first.tick(DT, world)
	assert_gt(first.shots_fired(), 0, "a live cannon fires its aimed bursts")
	field.clear(BulletField.Team.ENEMY)

	world.damage(first.hitbox, first.health().max_hp + 1.0, first.global_position)
	assert_true(first.health().is_dead, "the cannon can be destroyed")
	assert_eq(first.shots_fired(), 0, "its guns are gone")
	for i in 180:
		first.tick(DT, world)
	assert_eq(field.count(BulletField.Team.ENEMY), 0, "a destroyed cannon fires nothing")
	assert_false(other.health().is_dead, "the other cannon keeps firing")
	assert_almost_eq(b.health().hp, boss_hp, 0.001, "destroying a part never hurts the tyrant")

	world.damage(other.hitbox, other.health().max_hp + 1.0, other.global_position)
	assert_true(other.health().is_dead, "the second cannon is destructible too")
	assert_false(_core(b).armored, "the core stays reachable when the cannons die")
	assert_true(_core(b).is_damageable(), "the tyrant's weak point can be hit")
