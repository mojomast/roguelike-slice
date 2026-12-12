extends GutTest
## BOS-7: the Seraph Engine, a data-only end boss built by BossFactory.
## Three phases (Halo, Wings, Judgement), two destructible wings that each
## fire sweeping fans, and a core that stays reachable throughout.

const BOSS := preload("res://data/bosses/seraph_engine.tres")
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


func test_seraph_engine_builds_from_def() -> void:
	assert_eq(BOSS.id, &"seraph_engine")
	assert_eq(BOSS.display_name, "Seraph Engine")
	assert_eq(BOSS.phases.size(), 3, "the Seraph Engine has three phases")
	assert_eq(BOSS.parts.size(), 2, "two destructible wings")

	assert_almost_eq(BOSS.hp, DREADNOUGHT.hp, 8.0, "hp is close to the Dreadnought's")
	assert_almost_eq(BOSS.size.x, 384.0, 2.0, "the hull is about 384 px wide")
	assert_almost_eq(BOSS.size.y, 288.0, 2.0, "the hull is about 288 px tall")
	assert_eq(BOSS.core_sprite_key, "boss_core_warden_core", "the shared warden core art")
	assert_true(BOSS.sprite_key != "", "the hull names a placeholder art key")

	assert_eq(BOSS.phases[0].patterns[0].id, &"seraph_halo")
	assert_eq(BOSS.phases[1].patterns[0].id, &"seraph_wings")
	assert_eq(BOSS.phases[2].patterns[0].id, &"seraph_judgement")

	var b := _build(BOSS)
	assert_eq(b.entity_id, &"seraph_engine")
	assert_eq(b.def, BOSS)
	assert_almost_eq(b.health().max_hp, BOSS.hp, 0.001, "the core pool drives the fight")

	var core := _core(b)
	assert_not_null(core, "the core hurtbox is built")
	assert_false(core.armored, "the wings do not shield the core")

	var parts := _parts(b)
	assert_eq(parts.size(), 2, "the factory builds both wings")
	for part in parts:
		assert_gt(part.health().max_hp, 0.0, "%s has its own pool" % part.part_def.id)
		assert_false(part.part_def.patterns.is_empty(), "%s fires its own shots" % part.part_def.id)
		assert_eq(part.part_def.patterns[0].id, &"seraph_wings",
				"%s fires the sweeping wing fan" % part.part_def.id)


func test_seraph_engine_has_three_phases() -> void:
	assert_eq(BOSS.phases[0].display_name, "Halo")
	assert_eq(BOSS.phases[1].display_name, "Wings")
	assert_eq(BOSS.phases[2].display_name, "Judgement")
	assert_eq(BOSS.phases[0].starts_below, 1.0, "Halo is the opening phase")
	assert_true(BOSS.phases[1].starts_below < 1.0, "Wings comes after Halo")
	assert_true(BOSS.phases[2].starts_below < BOSS.phases[1].starts_below,
			"Judgement is the last phase")
	assert_true(BOSS.phases[2].starts_below <= 0.33, "Judgement waits for the last third")

	var halo: PatternDef = BOSS.phases[0].patterns[0]
	assert_eq(halo.shape, PatternDef.Shape.RING, "Halo fires rings")
	assert_true(halo.spin_deg > 0.0, "each ring rotates, leaving a moving gap")
	assert_lt(halo.speed, 120.0, "the rings drift slowly")
	assert_gte(halo.count, 12, "the ring is dense enough to read as a halo")

	var wings: PatternDef = BOSS.phases[1].patterns[0]
	assert_true(wings.aimed, "the wing fans aim at the player")
	assert_eq(wings.shape, PatternDef.Shape.FAN, "the wings fire fans")
	assert_gt(wings.spread_deg, 50.0, "the fan is wide")
	assert_true(wings.spin_deg > 0.0, "successive fans sweep across the arena")

	var judgement: PatternDef = BOSS.phases[2].patterns[0]
	assert_true(judgement.aimed, "Judgement aims its lines at the player")
	assert_gte(judgement.count, 7, "the aimed lines are dense")
	assert_eq(BOSS.phases[2].patterns.size(), 2, "Judgement alternates two patterns")
	var spiral: PatternDef = BOSS.phases[2].patterns[1]
	assert_true(spiral.spin_deg > 0.0, "the second half is a spiral")
	assert_gt(spiral.speed, 200.0, "the spiral is fast")

	var b := _build(BOSS)
	var brain := b.get_component(BossBrain) as BossBrain
	_finish_entrance(b, BOSS)
	assert_eq(brain.phase_index, 0, "the fight opens in Halo")

	b.health().damage(BOSS.hp * 0.4)
	brain.tick(DT, world)
	assert_eq(brain.phase_index, 1)
	assert_eq(BOSS.phases[1].display_name, "Wings")

	b.health().damage(BOSS.hp * 0.26)
	brain.tick(DT, world)
	assert_eq(brain.phase_index, 1, "Judgement waits until the wings are nearly gone")

	b.health().damage(BOSS.hp * 0.02)
	brain.tick(DT, world)
	assert_eq(brain.phase_index, 2)
	assert_eq(BOSS.phases[2].display_name, "Judgement")
	assert_lt(b.health().fraction(), 0.33)


func test_seraph_engine_wing_parts_are_destructible() -> void:
	var b := _build(BOSS)
	_finish_entrance(b, BOSS)
	var core := _core(b)
	var parts := _parts(b)
	assert_eq(parts.size(), 2, "both wings are mounted")
	assert_false(core.armored, "the wings do not shield the core")

	b.position = Vector2(900, 360)
	var wing := parts[0]
	var other := parts[1]
	for i in 150:
		wing.tick(DT, world)
	assert_gt(wing.shots_fired(), 0, "a live wing fires its own fan")
	field.clear(BulletField.Team.ENEMY)

	var boss_hp := b.health().hp
	var wing_hp := wing.health().hp
	var other_hp := other.health().hp

	world.damage(other.hitbox, 12.0, other.global_position)
	assert_almost_eq(other.health().hp, other_hp - 12.0, 0.001, "the hit wing loses hp")
	assert_almost_eq(wing.health().hp, wing_hp, 0.001, "the other wing is untouched")
	assert_almost_eq(b.health().hp, boss_hp, 0.001, "part damage never feeds the core pool")

	world.damage(wing.hitbox, wing.health().max_hp + 1.0, wing.global_position)
	assert_true(wing.health().is_dead, "the wing can be destroyed")

	for i in 180:
		wing.tick(DT, world)
	assert_eq(wing.shots_fired(), 0, "a destroyed wing stops firing")
	assert_eq(field.count(BulletField.Team.ENEMY), 0, "its fans leave no bullets")

	assert_false(other.health().is_dead, "the other wing survives independently")
	assert_false(core.armored, "destroying a wing leaves the core reachable")
	assert_true(core.is_damageable(), "the core can still be hit")
