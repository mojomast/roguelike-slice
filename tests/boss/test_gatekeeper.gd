extends GutTest
## BOS-3: the Gatekeeper mid-boss. Data-only boss built from BossFactory:
## three phases, two destructible gate parts that shield the core, and a
## death that still clears the sector and sheds salvage.

const BOSS := preload("res://data/bosses/gatekeeper.tres")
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


func test_gatekeeper_builds_from_def() -> void:
	assert_eq(BOSS.id, &"gatekeeper")
	assert_eq(BOSS.phases.size(), 3, "the Gatekeeper has three phases")
	assert_eq(BOSS.parts.size(), 2, "two destructible gate parts")

	var total_hp := BOSS.hp
	for part: BossPartDef in BOSS.parts:
		assert_true(part.exposes_core, "%s shields the core" % part.id)
		total_hp += part.hp
	assert_almost_eq(total_hp, WARDEN.hp * 0.45, 5.0, "about 45% of the Core Warden's pool")

	var b := _build(BOSS)
	assert_eq(b.entity_id, &"gatekeeper")
	assert_eq(b.def, BOSS)
	assert_almost_eq(b.health().max_hp, BOSS.hp, 0.001)
	assert_eq(_parts(b).size(), 2, "the factory builds both gate parts")

	var core := _core(b)
	assert_not_null(core, "the core hurtbox is built")
	assert_true(core.armored, "the gates shield the core until they are shot")

	assert_eq(BOSS.phases[0].patterns[0].id, &"gatekeeper_lock")
	assert_eq(BOSS.phases[1].patterns[0].id, &"gatekeeper_sweep")
	assert_eq(BOSS.phases[2].patterns[0].id, &"gatekeeper_overdrive")
	assert_true(BOSS.phases[2].starts_below <= 0.25, "Overdrive waits for the last quarter")


func test_gatekeeper_phases_progress_with_damage() -> void:
	var b := _build(BOSS)
	var brain := b.get_component(BossBrain) as BossBrain
	_finish_entrance(b, BOSS)
	assert_eq(brain.phase_index, 0)
	assert_eq(BOSS.phases[0].display_name, "Lock")

	b.health().damage(BOSS.hp * 0.45)
	brain.tick(DT, world)
	assert_eq(brain.phase_index, 1)
	assert_eq(BOSS.phases[1].display_name, "Sweep")

	b.health().damage(BOSS.hp * 0.35)
	brain.tick(DT, world)
	assert_eq(brain.phase_index, 2)
	assert_eq(BOSS.phases[2].display_name, "Overdrive")
	assert_almost_eq(b.health().fraction(), 0.2, 0.001)


func test_gatekeeper_dies_and_drops() -> void:
	var w: GameWorld = add_child_autofree(GameWorld.new())
	w.set_physics_process(false)
	w._spawn_boss(BOSS)
	var boss := w.boss
	assert_not_null(boss)
	var brain := boss.get_component(BossBrain) as BossBrain
	var entrance: float = BOSS.phases[0].entrance_time
	for i in int(ceil(entrance / DT)) + 2:
		brain.tick(DT, w.ctx)

	var core := boss.get_node("CoreHitbox") as Hitbox
	for part in _parts(boss):
		w.ctx.damage(part.hitbox, part.health().max_hp + 1.0, part.global_position)
	assert_false(core.armored, "shooting both gates opens the core")

	watch_signals(EventBus)
	var live_before := w.pickups.live.size()
	w.ctx.damage(core, BOSS.hp * 0.5, core.global_position)
	assert_gt(w.pickups.live.size(), live_before, "losing health sheds salvage capsules")

	w.ctx.damage(core, BOSS.hp * 1.5, core.global_position)
	assert_true(boss.dead, "the Gatekeeper dies when the core is depleted")
	assert_signal_emitted(EventBus, "boss_defeated")
	assert_true(w.finished, "defeating the boss clears the sector")
