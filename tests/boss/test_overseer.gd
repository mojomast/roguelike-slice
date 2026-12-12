extends GutTest
## BOS-5: the Overseer, a data-only floating eye-fortress built by BossFactory.
## Three phases (Gaze, Cross, Storm), two destructible side pods and a
## telegraphed beam volley in every phase.

const BOSS := preload("res://data/bosses/overseer.tres")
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


## Ticks the brain until the next beam volley fires and returns how many
## beams that volley contained (0 if none fired inside the budget).
func _beam_volley(brain: BossBrain, seconds: float) -> int:
	var before := brain.beams_fired
	for i in int(ceil(seconds / DT)):
		brain.tick(DT, world)
		if brain.beams_fired > before:
			return brain.beams_fired - before
	return brain.beams_fired - before


func test_overseer_builds_from_def() -> void:
	assert_eq(BOSS.id, &"overseer")
	assert_eq(BOSS.display_name, "Overseer")
	assert_eq(BOSS.phases.size(), 3, "the Overseer has three phases")
	assert_eq(BOSS.parts.size(), 2, "two destructible side pods")
	assert_almost_eq(BOSS.hp, WARDEN.hp * 1.1, 2.0, "about 1.1x the Core Warden's pool")
	assert_almost_eq(BOSS.size.x, 320.0, 1.0, "the hull is about 320 px wide")
	assert_almost_eq(BOSS.size.y, 320.0, 1.0, "the hull is about 320 px tall")

	# Placeholder art until the parallel art bee lands boss_overseer /
	# boss_overseer_core; the intended keys are recorded in the progress note.
	assert_eq(BOSS.sprite_key, "boss_overseer", "hull uses the landed Overseer art (ART-B16N/P)")
	assert_eq(BOSS.core_sprite_key, "boss_overseer_core", "core uses the landed Overseer core art")

	assert_eq(BOSS.phases[0].display_name, "Gaze")
	assert_eq(BOSS.phases[1].display_name, "Cross")
	assert_eq(BOSS.phases[2].display_name, "Storm")
	assert_eq(BOSS.phases[0].patterns[0].id, &"overseer_fan")
	assert_eq(BOSS.phases[1].patterns[0].id, &"overseer_cross")
	assert_eq(BOSS.phases[2].patterns[0].id, &"overseer_storm")
	assert_true(BOSS.phases[1].starts_below < 1.0, "Cross comes after the opening phase")
	assert_true(BOSS.phases[2].starts_below < BOSS.phases[1].starts_below, "Storm is the last phase")
	assert_eq(BOSS.phases[0].beam_count, 1, "Gaze sweeps one beam")
	assert_eq(BOSS.phases[1].beam_count, 2, "Cross fires a beam pair")
	assert_eq(BOSS.phases[2].beam_count, 3, "Storm fires three beams")
	assert_gt(BOSS.phases[2].beam_spacing, BOSS.phases[2].beam_width * 2.0,
			"Storm beam gaps are wider than the beams")

	var b := _build(BOSS)
	assert_eq(b.entity_id, &"overseer")
	assert_eq(b.def, BOSS)
	assert_almost_eq(b.health().max_hp, BOSS.hp, 0.001)
	var parts := _parts(b)
	assert_eq(parts.size(), 2, "the factory builds both side pods")
	for part in parts:
		assert_gt(part.health().max_hp, 0.0, "%s has its own pool" % part.part_def.id)
		assert_false(part.part_def.patterns.is_empty(), "%s fires its own shots" % part.part_def.id)
		assert_true(part.part_def.patterns[0].aimed, "%s aims its shots" % part.part_def.id)

	var core := _core(b)
	assert_not_null(core, "the eye core hurtbox is built")
	assert_false(core.armored, "the two pods do not shield the core")


func test_overseer_phases_progress_with_damage() -> void:
	var b := _build(BOSS)
	var brain := b.get_component(BossBrain) as BossBrain
	_finish_entrance(b, BOSS)
	assert_eq(brain.phase_index, 0)
	assert_eq(BOSS.phases[0].display_name, "Gaze")

	b.health().damage(BOSS.hp * 0.5)
	brain.tick(DT, world)
	assert_eq(brain.phase_index, 1)
	assert_eq(BOSS.phases[1].display_name, "Cross")

	b.health().damage(BOSS.hp * 0.3)
	brain.tick(DT, world)
	assert_eq(brain.phase_index, 2)
	assert_eq(BOSS.phases[2].display_name, "Storm")
	assert_almost_eq(b.health().fraction(), 0.2, 0.001)


func test_overseer_uses_beams() -> void:
	var b := _build(BOSS)
	var brain := b.get_component(BossBrain) as BossBrain
	_finish_entrance(b, BOSS)
	for phase: BossPhaseDef in BOSS.phases:
		assert_gt(phase.beam_interval, 0.0, "%s telegraphs beams" % phase.display_name)

	var gaze := _beam_volley(brain, 6.0)
	assert_eq(gaze, 1, "Gaze sweeps a single beam about every 4 s")

	b.health().damage(BOSS.hp * 0.5)
	brain.tick(DT, world)
	assert_eq(brain.phase_index, 1)
	var cross := _beam_volley(brain, 8.0)
	assert_eq(cross, 2, "Cross fires a two-beam pair")

	b.health().damage(BOSS.hp * 0.3)
	brain.tick(DT, world)
	assert_eq(brain.phase_index, 2)
	var storm := _beam_volley(brain, 10.0)
	assert_eq(storm, 3, "Storm fires three beams with readable gaps")
	assert_gt(brain.beams_fired, gaze + cross, "the volleys keep coming")
