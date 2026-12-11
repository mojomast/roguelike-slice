extends GutTest
## Integration: the real generator, rules, enemies and scoring played end to
## end by the bot. Guards against unwinnable or trivial balance.

const SEEDS := [1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 11, 12]

var _reg: ModifierRegistry


func before_all() -> void:
	_reg = ModifierRegistry.load_dir()


func test_autopilot_never_reverses_into_itself() -> void:
	var run := RunState.new(1)
	var sim := run.build_round()
	for i in 100:
		var d := Autopilot.choose_dir(sim)
		assert_ne(d, -sim.dir)
		sim.queue_turn(d)
		sim.step()
		if not sim.alive:
			break


func test_headless_run_is_deterministic() -> void:
	assert_eq(HeadlessRun.play(42, _reg), HeadlessRun.play(42, _reg))


func test_round_one_is_clearable_by_the_bot() -> void:
	var cleared := 0
	for s in SEEDS:
		if HeadlessRun.play(s, _reg).rounds_cleared >= 1:
			cleared += 1
	assert_gte(cleared, int(SEEDS.size() * 0.75), "round 1 cleared on %d/%d seeds" % [cleared, SEEDS.size()])


func test_runs_are_not_trivial() -> void:
	var wins := 0
	var total_rounds := 0
	for s in SEEDS:
		var r := HeadlessRun.play(s, _reg)
		total_rounds += r.rounds_cleared
		if r.won:
			wins += 1
	gut.p("bot wins %d/%d, avg rounds cleared %.2f" % [wins, SEEDS.size(), float(total_rounds) / SEEDS.size()])
	assert_lt(wins, SEEDS.size(), "a naive bot should not win every run")
	assert_gt(total_rounds, SEEDS.size(), "the bot should usually get past round 1")


func test_upgrades_are_applied_between_rounds() -> void:
	for s in SEEDS:
		var r := HeadlessRun.play(s, _reg)
		if r.rounds_cleared >= 2:
			assert_gte(r.modifiers.size(), 1)
			return
	fail_test("no seed reached round 3")
