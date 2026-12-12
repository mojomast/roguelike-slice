extends GutTest

const STAGE := preload("res://data/stages/stage_1.tres")
const SPINNER := preload("res://data/enemies/spinner.tres")
const SEEDS: Array[int] = [1, 2, 3, 4, 5]
const RATE_SEED_COUNT := 40


func test_no_elites_at_rank_zero() -> void:
	for seed_value in SEEDS:
		var schedule := StageDirector.build_schedule(STAGE, SeededRng.new(seed_value), 0.0)
		assert_gt(schedule.size(), 0, "the stage still spawns at rank 0")
		for entry in schedule:
			assert_false(bool(entry.get("elite", false)), "rank 0 never flags an elite")


func test_elite_rate_grows_with_rank_and_is_seeded() -> void:
	assert_eq(StageDirector.elite_chance_for_rank(0.0), 0.0)
	assert_almost_eq(StageDirector.elite_chance_for_rank(100.0), StageDirector.ELITE_CHANCE_CAP, 0.0001)
	assert_lt(StageDirector.elite_chance_for_rank(1.0), StageDirector.elite_chance_for_rank(4.0))

	var low_rate := _elite_rate(1.0)
	var high_rate := _elite_rate(4.0)
	assert_gt(low_rate, 0.0, "rank 1 can roll elites")
	assert_gt(high_rate, low_rate, "the elite rate grows with rank")

	var a := StageDirector.build_schedule(STAGE, SeededRng.new(42), 2.0)
	var b := StageDirector.build_schedule(STAGE, SeededRng.new(42), 2.0)
	assert_eq(a.size(), b.size())
	for i in a.size():
		assert_eq(bool(a[i].get("elite", false)), bool(b[i].get("elite", false)),
			"the same seed gives the same elite flags")

	var used := SeededRng.new(42)
	StageDirector.build_schedule(STAGE, used, 4.0)
	var expected := _parent_after_old_draws(42)
	for i in 8:
		assert_almost_eq(used.randf(), expected.randf(), 0.000001,
			"elite rolls come from the child RNG, not the parent")


func test_elite_has_more_hp_and_score_and_tint() -> void:
	var def := SPINNER as EnemyDef
	var plain := EnemyFactory.build(def, Vector2(900, 300))
	var elite := EnemyFactory.build(def, Vector2(900, 300), false, true)
	add_child_autofree(plain)
	add_child_autofree(elite)

	assert_almost_eq(elite.health().max_hp, def.hp * EnemyFactory.ELITE_HP_MULT, 0.001)
	assert_gt(elite.health().max_hp, plain.health().max_hp)
	assert_eq(elite.points, int(round(float(def.points) * EnemyFactory.ELITE_POINTS_MULT)))
	assert_gt(elite.points, plain.points)

	var plain_sprite := plain.get_component(SkinnedSprite) as SkinnedSprite
	var elite_sprite := elite.get_component(SkinnedSprite) as SkinnedSprite
	assert_not_null(plain_sprite)
	assert_not_null(elite_sprite)
	assert_ne(elite_sprite.tint, plain_sprite.tint, "elites are tinted")
	assert_gt(elite_sprite.tint.r, elite_sprite.tint.b, "the tint is warm")
	assert_gt(elite_sprite.tint.g, elite_sprite.tint.b, "the tint is gold")

	assert_eq(elite.get_component(Hitbox).radius, plain.get_component(Hitbox).radius)
	assert_eq(elite.get_component(Emitter).patterns.size(), plain.get_component(Emitter).patterns.size())


## Advances a reference RNG through only the draws build_schedule used before
## elites existed (jitter, then mirror when the wave is mirrorable).
func _parent_after_old_draws(seed_value: int) -> SeededRng:
	var ref := SeededRng.new(seed_value)
	for w in STAGE.waves:
		if w.enemy == null:
			continue
		ref.randf()
		if w.mirrorable:
			ref.chance(0.5)
	return ref


func _elite_rate(rank: float) -> float:
	var elite := 0
	var total := 0
	for seed_value in range(1, RATE_SEED_COUNT + 1):
		var schedule := StageDirector.build_schedule(STAGE, SeededRng.new(seed_value), rank)
		total += schedule.size()
		for entry in schedule:
			if bool(entry.get("elite", false)):
				elite += 1
	return float(elite) / float(total)
