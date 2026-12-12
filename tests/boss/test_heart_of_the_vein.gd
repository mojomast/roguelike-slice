extends GutTest
## BOS-8: the Heart of the Vein, the blood level's end boss. Data-only, built
## from BossFactory: three phases (Pulse, Arteries, Bleed-out), three
## destructible artery parts that lash aimed lines, and a beating hull close to
## the Dreadnought in size and HP.

const BOSS := preload("res://data/bosses/heart_of_the_vein.tres")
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


func test_heart_builds_from_def() -> void:
	assert_eq(BOSS.id, &"heart_of_the_vein")
	assert_eq(BOSS.display_name, "Heart of the Vein")
	assert_eq(BOSS.phases.size(), 3, "the heart has three phases")
	assert_eq(BOSS.parts.size(), 3, "three destructible artery parts")
	assert_almost_eq(BOSS.hp, DREADNOUGHT.hp, 8.0, "its pool is close to the Dreadnought's")
	assert_almost_eq(BOSS.size.x, 352.0, 2.0, "the heart is about 352 px wide")
	assert_almost_eq(BOSS.size.y, 320.0, 2.0, "the heart is about 320 px tall")

	# Placeholder hull until the parallel art bee lands boss_heart_of_the_vein;
	# the intended key is recorded in the progress note.
	assert_eq(BOSS.sprite_key, "boss_overseer", "placeholder art key (see BOS-8 note)")
	assert_eq(BOSS.core_sprite_key, "boss_core_warden_core", "the shared glowing core")
	assert_gt(BOSS.core_radius, 0.0, "the weak point has a hurtbox")
	assert_false(BOSS.hull_circles.is_empty(), "armoured plates ring the core")

	assert_eq(BOSS.phases[0].display_name, "Pulse")
	assert_eq(BOSS.phases[1].display_name, "Arteries")
	assert_eq(BOSS.phases[2].display_name, "Bleed-out")
	assert_eq(BOSS.phases[0].patterns[0].id, &"heart_pulse")
	assert_eq(BOSS.phases[1].patterns[0].id, &"heart_artery_lash")
	assert_eq(BOSS.phases[2].patterns[1].id, &"heart_bleed")
	assert_true(BOSS.phases[1].starts_below < 1.0, "Arteries comes after the opening phase")
	assert_true(BOSS.phases[2].starts_below < BOSS.phases[1].starts_below, "Bleed-out is the last phase")
	assert_true(BOSS.phases[2].starts_below <= 0.3, "Bleed-out starts below about 30% hp")
	assert_almost_eq(BOSS.phases[0].fire_interval, 1.2, 0.05, "one slow heartbeat every 1.2 s")

	var pulse: PatternDef = BOSS.phases[0].patterns[0]
	assert_eq(pulse.shape, PatternDef.Shape.RING, "Pulse fires a ring of blood drops")
	assert_true(pulse.spin_deg > 0.0, "each ring rotates, so the gaps move")
	assert_lt(pulse.count, 24, "the ring is sparse enough to leave gaps")
	assert_gte(pulse.count, 8, "still a full ring of drops")
	assert_lt(pulse.speed, 160.0, "blood drops drift slowly")

	var lash: PatternDef = BOSS.phases[1].patterns[0]
	assert_true(lash.aimed, "Arteries aim at the player")
	assert_eq(lash.count, 3, "each artery lashes a three-bullet line")
	assert_gt(lash.speed, 300.0, "the lash is fast")

	var bleed: PatternDef = BOSS.phases[2].patterns[1]
	assert_false(bleed.aimed, "bleed rain falls straight down")
	assert_almost_eq(bleed.angle_deg, 90.0, 0.001, "rain heads down the screen")
	assert_lt(bleed.speed, 140.0, "the rain falls slowly")
	assert_lt(bleed.offset.y, 0.0, "drops start above the heart")
	assert_gte(bleed.count, 3, "a small falling spread")

	var b := _build(BOSS)
	assert_eq(b.entity_id, &"heart_of_the_vein")
	assert_eq(b.def, BOSS)
	assert_almost_eq(b.health().max_hp, BOSS.hp, 0.001)
	var core := _core(b)
	assert_not_null(core, "the core hurtbox is built")
	assert_false(core.armored, "the arteries do not shield the core")

	var parts := _parts(b)
	assert_eq(parts.size(), 3, "the factory builds all three arteries")
	for part in parts:
		assert_gt(part.health().max_hp, 0.0, "%s has its own pool" % part.part_def.id)
		assert_false(part.part_def.patterns.is_empty(), "%s fires its own shots" % part.part_def.id)
		assert_true(part.part_def.patterns[0].aimed, "%s aims its lash" % part.part_def.id)
		assert_eq(part.part_def.patterns[0].count, 3, "%s lashes three bullets" % part.part_def.id)


func test_heart_has_three_phases() -> void:
	var b := _build(BOSS)
	var brain := b.get_component(BossBrain) as BossBrain
	_finish_entrance(b, BOSS)
	assert_eq(brain.phase_index, 0)
	assert_eq(BOSS.phases[0].display_name, "Pulse")
	for phase: BossPhaseDef in BOSS.phases:
		assert_not_null(phase.move, "%s has a movement recipe" % phase.display_name)
		assert_gt(phase.fire_interval, 0.0, "%s fires on a timer" % phase.display_name)

	b.health().damage(BOSS.hp * 0.4)
	brain.tick(DT, world)
	assert_eq(brain.phase_index, 1)
	assert_eq(BOSS.phases[1].display_name, "Arteries")
	assert_almost_eq(b.health().fraction(), 0.6, 0.001)

	b.health().damage(BOSS.hp * 0.35)
	brain.tick(DT, world)
	assert_eq(brain.phase_index, 2)
	assert_eq(BOSS.phases[2].display_name, "Bleed-out")
	assert_almost_eq(b.health().fraction(), 0.25, 0.001)

	b.health().damage(BOSS.hp * 0.1)
	brain.tick(DT, world)
	assert_eq(brain.phase_index, 2, "Bleed-out stays to the end")


func test_heart_artery_parts_are_destructible() -> void:
	var b := _build(BOSS)
	_finish_entrance(b, BOSS)
	b.position = Vector2(900, 360)
	var parts := _parts(b)
	assert_eq(parts.size(), 3, "three arteries")

	var first := parts[0]
	var others: Array[BossPart] = []
	for p in parts:
		if p != first:
			others.append(p)
	var boss_hp := b.health().hp
	var first_hp := first.health().hp
	var other_hp := others[0].health().hp

	world.damage(first.hitbox, 12.0, first.global_position)
	assert_almost_eq(first.health().hp, first_hp - 12.0, 0.001, "the hit artery loses hp")
	assert_almost_eq(others[0].health().hp, other_hp, 0.001, "the other arteries are untouched")
	assert_almost_eq(b.health().hp, boss_hp, 0.001, "part damage never feeds the heart's pool")

	for i in 240:
		first.tick(DT, world)
	assert_gt(first.shots_fired(), 0, "a live artery lashes its aimed line")
	field.clear(BulletField.Team.ENEMY)

	world.damage(first.hitbox, first.health().max_hp + 1.0, first.global_position)
	assert_true(first.health().is_dead, "the artery can be destroyed")
	assert_eq(first.shots_fired(), 0, "its guns are gone")
	for i in 180:
		first.tick(DT, world)
	assert_eq(field.count(BulletField.Team.ENEMY), 0, "a destroyed artery fires nothing")
	assert_false(others[0].health().is_dead, "the other arteries keep lashing")
	assert_almost_eq(b.health().hp, boss_hp, 0.001, "destroying a part never hurts the heart")

	for p in others:
		world.damage(p.hitbox, p.health().max_hp + 1.0, p.global_position)
		assert_true(p.health().is_dead, "%s is destructible too" % p.part_def.id)
	assert_false(_core(b).armored, "the core stays reachable when the arteries die")
	assert_true(_core(b).is_damageable(), "the heart's weak point can be hit")
