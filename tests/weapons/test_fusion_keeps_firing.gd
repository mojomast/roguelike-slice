extends GutTest
## Every fusion recipe, Bone Saw included, has to leave the player able to
## deal damage. That has to survive a sector change and a heat-gauge snapshot:
## the gauge stores absolute timestamps, and a new sector starts its clock at 0.

const LAYOUT := preload("res://data/power_bar/classic.tres")
const SPINNER := preload("res://data/enemies/spinner.tres")
const DT := GameWorld.DT
const PREFERRED := {
	&"kinetic": &"shot",
	&"split": &"double",
	&"beam": &"laser",
	&"pierce": &"rail",
	&"arc": &"arc",
	&"blast": &"missile",
	&"wave": &"ripple",
}

var world: GameWorld
var intent: ScriptedIntent


class ScriptedIntent:
	extends RefCounted

	var fire := true

	func read(_world: WorldContext, _can_activate: bool) -> PlayerIntent:
		return PlayerIntent.make(Vector2.ZERO, fire, false)


func before_each() -> void:
	intent = ScriptedIntent.new()
	world = GameWorld.new()
	add_child_autofree(world)
	world.set_physics_process(false)
	var rules := RuleSet.new()
	rules.values["fusion_slots"] = 8
	world.setup_run(LAYOUT, rules, 3, intent)
	world.begin_sector(_stage(), rules, SeededRng.new(4), 0)


func test_every_fusion_fires_before_and_after_a_sector_and_a_snapshot() -> void:
	for recipe in FusionLibrary.recipes():
		_arm(recipe.requires)
		var core := world.controller.weapons.fusion
		assert_not_null(core.recipe, "%s ignites from %s (core %s)" % [recipe.id, recipe.requires, core.essences()])
		assert_eq(core.recipe.id, recipe.id, "%s wins for %s (core %s)" % [recipe.id, recipe.requires, core.essences()])
		_assert_damaging("%s before the sector change" % recipe.id)
		var blob := world.feel.kit.heat.to_dict()
		world.feel.kit.heat.from_dict(blob)
		world.begin_sector(_stage(), world.ctx.rules, SeededRng.new(5), 1, null, 1)
		_assert_damaging("%s after the sector change and heat snapshot" % recipe.id)


func test_playthrough_bone_saw_chips_still_fire() -> void:
	# Owner's sector 3/5 panel: BM, PR, SP, BL, BM with LASER in hand.
	_arm(PackedStringArray(["beam", "pierce", "split", "blast", "beam"]))
	var core := world.controller.weapons.fusion
	assert_eq(core.recipe.id, &"bone_saw", "playthrough chips resolved to %s from %s" % [str(core.recipe.id), str(core.essences())])
	assert_eq(core.essences(), [&"beam", &"pierce", &"split", &"blast", &"beam"] as Array[StringName])
	_assert_damaging("bone saw playthrough loadout")
	var blob := world.feel.kit.heat.to_dict()
	world.feel.kit.heat.from_dict(blob)
	world.begin_sector(_stage(), world.ctx.rules, SeededRng.new(6), 1, null, 1)
	_assert_damaging("bone saw playthrough loadout after the sector change")


func test_bone_saw_overheat_lock_does_not_survive_a_new_sector_clock() -> void:
	_arm(PackedStringArray(["beam", "pierce"]))
	assert_eq(world.controller.weapons.fusion.recipe.id, &"bone_saw")
	var heat := world.feel.kit.heat
	heat.heat_per_shot = 1.0
	assert_true(heat.try_fire(48.0), "the shot that fills the gauge still fires")
	assert_true(heat.is_overheated(48.0), "end of a long sector can be overheated")
	var restored := HeatGauge.new().from_dict(heat.to_dict())
	world.feel.kit.heat = restored
	assert_true(restored.is_overheated(48.0), "the snapshot keeps the lock on the old clock")
	world.ctx.time = 48.0
	world.begin_sector(_stage(), world.ctx.rules, SeededRng.new(7), 1, null, 1)
	_assert_damaging("bone saw after an overheat snapshot on a restarted sector clock", 200)


func test_heat_lock_does_not_follow_a_restarted_clock() -> void:
	var heat := HeatGauge.new()
	heat.configure(1.0, HeatGauge.DEFAULT_COOL_PER_S, HeatGauge.DEFAULT_OVERHEAT_LOCKOUT_S)
	assert_true(heat.try_fire(48.0))
	assert_true(heat.is_overheated(48.0))
	var restored := HeatGauge.new().from_dict(heat.to_dict())
	restored.rebase(0.0)
	restored.tick(2.0, 2.0)
	assert_false(restored.is_overheated(2.0), "a clock at 0 does not keep a lock stamped at 48s")


func _stage() -> StageDef:
	var stage := StageDef.new()
	stage.id = &"fusion_fire"
	stage.display_name = "Fusion"
	stage.duration = 600.0
	stage.scroll_speed = 0.0
	return stage


func _arm(essences: PackedStringArray) -> void:
	var weapons := world.controller.weapons
	var rules := world.ctx.rules
	var bar := world.controller.receiver.bar
	weapons.on_power_lost(rules)
	weapons.stop_beams()
	bar.levels[&"double"] = 0
	bar.levels[&"laser"] = 0
	bar.levels[&"missile"] = 0
	var primary := _preferred(StringName(essences[0]))
	var absorb: Array[StringName] = []
	var infuse: Array[StringName] = []
	var seen := {primary: true}
	for i in range(1, essences.size()):
		var gun := _preferred(StringName(essences[i]))
		if bool(seen.get(gun, false)):
			infuse.append(StringName(essences[i]))
		else:
			absorb.append(gun)
			seen[gun] = true
	var origins := _origins()
	for id in absorb:
		rules.values["shot_weapon"] = String(id)
		weapons.update(DT, world.ctx, false, origins, bar)
	rules.values["shot_weapon"] = String(primary)
	weapons.update(DT, world.ctx, false, origins, bar)
	for essence in infuse:
		weapons.infuse(essence)
	weapons.update(DT, world.ctx, false, origins, bar)


func _preferred(essence: StringName) -> StringName:
	return StringName(PREFERRED[essence])


func _origins() -> Array[Vector2]:
	var origins: Array[Vector2] = [world.player.position + Vector2(26, 0)]
	return origins


func _assert_damaging(label: String, ticks: int = 90) -> void:
	world.clear_field()
	world.controller.health.invulnerable_time = 30.0
	world.player.position = PlayerController.SPAWN_POINT
	world._spawn_enemy(SPINNER, Vector2(360, 360), false, -1, false)
	assert_gt(world.ctx.enemies.size(), 0, "%s spawned a target" % label)
	var enemy: Entity = world.ctx.enemies[world.ctx.enemies.size() - 1]
	enemy.position = Vector2(360, 360)
	var mover := enemy.get_component(Mover) as Mover
	if mover != null:
		var move := MoveDef.new()
		move.kind = MoveDef.Kind.LINEAR
		move.velocity = Vector2.ZERO
		mover.set_move(move)
	var before := enemy.health().hp
	for _i in ticks:
		world.step(DT)
		if not is_instance_valid(enemy) or enemy.dead or enemy.health().hp < before:
			break
	var dealt := before
	if is_instance_valid(enemy):
		dealt = before - enemy.health().hp
	assert_gt(dealt, 0.0, "%s still deals damage" % label)
