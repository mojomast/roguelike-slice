extends GutTest
## WIRE-ENEMY: bosses step phases one threshold at a time, telegraph the
## next volley, and seal exposing parts on the weak-point cycle.


const WARDEN := preload("res://data/bosses/core_warden.tres")
const GATE := preload("res://data/bosses/gatekeeper.tres")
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
	var boss := BossFactory.build(def)
	add_child_autofree(boss)
	for hb in boss.get_components(Hitbox):
		(hb as Hitbox).attach(combat)
	return boss


func _brain(boss: Entity) -> BossBrain:
	return boss.get_component(BossBrain) as BossBrain


func _parts(boss: Entity) -> Array[BossPart]:
	var out: Array[BossPart] = []
	for child in boss.get_children():
		if child is BossPart:
			out.append(child as BossPart)
	return out


func _core(boss: Entity) -> Hitbox:
	return boss.get_node(^"CoreHitbox") as Hitbox


func test_skipped_hp_thresholds_advance_one_phase_per_tick() -> void:
	var boss := _build(WARDEN)
	var brain := _brain(boss)
	brain.tick(DT, world)
	assert_eq(brain.phase_index, 0)
	boss.health().damage(WARDEN.hp * 0.9)
	brain.tick(DT, world)
	assert_eq(brain.phase_index, 1, "a skipping hit still plays the middle phase")
	brain.tick(DT, world)
	assert_eq(brain.phase_index, 2, "the next tick finishes the skipped threshold")


func test_phase_volley_gets_a_telegraph() -> void:
	var boss := _build(WARDEN)
	var brain := _brain(boss)
	brain.tick(DT, world)
	boss.health().damage(WARDEN.hp * 0.45)
	brain.tick(DT, world)
	assert_eq(brain.phase_index, 1)
	var shown := 0
	for row in brain.pressure._telegraphs:
		var entry: Dictionary = row
		if bool(entry.get("shown", false)):
			shown += 1
		assert_gt(float(entry.get("warn_len", 0.0)), 0.0)
	assert_gt(shown, 0, "the phase change raises a warning before the volley")


func test_exposing_parts_seal_and_core_opens_when_they_die() -> void:
	var boss := _build(GATE)
	var brain := _brain(boss)
	var entrance := GATE.phases[0].entrance_time
	for _i in int(ceil(entrance / DT)) + 2:
		brain.tick(DT, world)
	assert_false(brain.is_entering())
	var core := _core(boss)
	assert_true(core.armored, "the gates still shield the core")
	while brain.pressure.fight_time < BossPressure.WEAK_OPEN_S:
		brain.tick(DT, world)
	brain.tick(DT, world)
	var sealed := 0
	var open := 0
	for part in _parts(boss):
		var id := String(part.part_def.id)
		if brain.pressure.weak_points.is_exposed(id, brain.pressure.fight_time):
			open += 1
		else:
			sealed += 1
	assert_eq(sealed, 1, "one gate seals when its cycle closes")
	assert_eq(open, 1, "the staggered gate stays open")
	assert_true(core.armored, "a sealed gate is still alive, so the core stays shut")
	assert_almost_eq(brain.pressure.core_damage_scale(), WeakPointModel.ARMORED_MULT, 0.001)
	for part in _parts(boss):
		world.damage(part.hitbox, part.health().max_hp + 1.0, part.global_position)
	assert_false(core.armored, "destroying both gates opens the core")
	assert_true(brain.pressure.weak_points.armor_broken())
	assert_almost_eq(brain.pressure.core_damage_scale(), 1.0, 0.001)
