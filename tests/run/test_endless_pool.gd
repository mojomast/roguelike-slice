extends GutTest
## WIRE-ENDLESS-VARIETY contract tests: EndlessPool is a pure, deterministic
## selector for endless-mode enemy variants and boss overrides.

const TWIN := "res://data/bosses/twin_lattice.tres"
const ENEMY_DIR := "res://data/enemies/"


func test_early_waves_are_grunt_only() -> void:
	for wave in [0, 1, 2]:
		for roll in [0.0, 0.5, 0.999]:
			var ids := EndlessPool.pick_enemy_ids(wave, roll)
			assert_true(ids.is_empty(),
				"wave %d roll %.3f keeps the grunt-only path" % [wave, roll])


func test_later_waves_unlock_variants_in_order() -> void:
	var swarm := EndlessPool.SWARM_IDS
	var heavy := EndlessPool.HEAVY_IDS
	var elite := EndlessPool.ELITE_IDS

	var wave3 := EndlessPool.pick_enemy_ids(3, 0.42)
	assert_false(wave3.is_empty(), "wave 3 mixes in swarm variants")
	for id in wave3:
		assert_true(swarm.has(id), "wave 3 only draws swarm variants, got %s" % id)

	var wave5 := EndlessPool.pick_enemy_ids(5, 0.42)
	assert_false(wave5.is_empty(), "wave 5 still has swarm variants")
	for id in wave5:
		assert_true(swarm.has(id), "wave 5 has not unlocked heavies yet, got %s" % id)

	var wave6 := EndlessPool.pick_enemy_ids(6, 0.42)
	var saw_heavy := false
	for id in wave6:
		assert_false(elite.has(id), "wave 6 has not unlocked elites yet, got %s" % id)
		if heavy.has(id):
			saw_heavy = true
	assert_true(saw_heavy, "wave 6 unlocks the heavy variants")

	var wave8 := EndlessPool.pick_enemy_ids(8, 0.42)
	for id in wave8:
		assert_false(elite.has(id), "wave 8 still has no elites, got %s" % id)

	var wave9 := EndlessPool.pick_enemy_ids(9, 0.42)
	var saw_elite := false
	var saw_lower := false
	for id in wave9:
		if elite.has(id):
			saw_elite = true
		if swarm.has(id) or heavy.has(id):
			saw_lower = true
	assert_true(saw_elite, "wave 9 unlocks the elite variants")
	assert_true(saw_lower, "wave 9 still mixes in the earlier tiers")


func test_every_pool_id_has_an_enemy_file() -> void:
	var ids := EndlessPool.all_ids()
	assert_gt(ids.size(), 0, "the pool names at least one variant")
	for id in ids:
		var path := "%s%s.tres" % [ENEMY_DIR, String(id)]
		assert_true(ResourceLoader.exists(path), "pool id %s has a def at %s" % [id, path])
		var def := load(path) as EnemyDef
		assert_not_null(def, "pool id %s loads an EnemyDef" % id)
		if def != null:
			assert_eq(def.id, id, "pool id %s matches its def id" % id)


func test_second_boss_wave_picks_twin_lattice() -> void:
	assert_true(ResourceLoader.exists(TWIN), "the Twin Lattice def ships")
	assert_not_null(load(TWIN) as BossDef, "the Twin Lattice def loads as a BossDef")
	assert_eq(EndlessPool.pick_boss_path(5), "",
		"the first boss wave keeps the stage boss")
	assert_eq(EndlessPool.pick_boss_path(10), TWIN,
		"the second boss wave uses the Twin Lattice")
	assert_eq(EndlessPool.pick_boss_path(15), "",
		"the third boss wave returns to the stage boss")
	assert_eq(EndlessPool.pick_boss_path(20), TWIN,
		"the fourth boss wave uses the Twin Lattice again")
	assert_eq(EndlessPool.pick_boss_path(7), "",
		"non-boss waves have no boss override")


func test_pick_is_deterministic() -> void:
	for wave in range(1, 16):
		for roll in [0.0, 0.25, 0.75]:
			var first := EndlessPool.pick_enemy_ids(wave, roll)
			var second := EndlessPool.pick_enemy_ids(wave, roll)
			assert_eq(first, second,
				"wave %d roll %.2f picks the same ids twice" % [wave, roll])
		assert_eq(EndlessPool.pick_boss_path(wave), EndlessPool.pick_boss_path(wave),
			"wave %d picks the same boss twice" % wave)
