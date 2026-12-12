extends GutTest
## SCR-1: overflow capsules from the power bar bank points into the run score.

const LAYOUT := preload("res://data/power_bar/classic.tres")
const STAGE := preload("res://data/stages/stage_1.tres")


func _rules(effects: Dictionary = {}) -> RuleSet:
	var rules := RuleSet.new()
	if not effects.is_empty():
		var upgrade := UpgradeDef.new()
		upgrade.effects = effects
		rules.apply(upgrade)
	return rules


func _world(rules: RuleSet) -> GameWorld:
	var world: GameWorld = add_child_autofree(GameWorld.new())
	world.set_physics_process(false)
	world.setup_run(LAYOUT, rules, 3, Autopilot.new())
	world.begin_sector(STAGE, rules, SeededRng.new(1), 0)
	return world


func _max_bar(receiver: PowerUpReceiver) -> void:
	for slot: PowerSlotDef in receiver.bar.layout.slots:
		receiver.bar.levels[slot.id] = receiver.bar.max_level(slot.id)


func test_overflow_points_reach_score_keeper() -> void:
	var world := _world(_rules({"capsule_overflow_score": 25, "score_mult": 2.0}))
	var receiver := world.controller.receiver
	_max_bar(receiver)
	var before := world.score.score
	receiver.collect()
	assert_eq(world.score.score, before + 50, "25 overflow points x2 score_mult reach the run score")


func test_no_overflow_no_points() -> void:
	var world := _world(_rules({"capsule_overflow_score": 25}))
	var receiver := world.controller.receiver
	var before := world.score.score
	receiver.collect()
	assert_eq(world.score.score, before, "a normal capsule pays no points")
	assert_eq(receiver.bar.cursor, 0, "the cursor still advances")
