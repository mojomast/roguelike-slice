extends GutTest
## EVO-BR-1: route branch resources, deterministic seeded choice, and the
## branch validator (reachable exits, signage lead, safe transition spawns,
## option differentiation).

const ROUTE_PATH := "res://data/routes/neon_reef_fork_a.tres"
const TRACK_PATH := "res://data/levels/tracks/level_1_track.tres"
const DART := preload("res://data/enemies/dart.tres")
const WEAVER := preload("res://data/enemies/weaver.tres")
const SPINNER := preload("res://data/enemies/spinner.tres")


func _layer(n: StringName, f: float) -> SegmentLayerDef:
	var l := SegmentLayerDef.new()
	l.name = n
	l.factor = f
	return l


func _synthetic_track(segment_count: int = 4) -> LevelTrackDef:
	var t := LevelTrackDef.new()
	t.id = &"route_test_track"
	t.default_layers = [_layer(&"far", 0.25), _layer(&"near", 0.75)]
	for i in segment_count:
		var s := SegmentDef.new()
		s.id = StringName("seg%d" % i)
		s.width = 2048.0
		s.boss_arena = i == segment_count - 1
		t.segments.append(s)
	return t


func _wave(at: float, formation: WaveDef.Formation = WaveDef.Formation.LINE) -> WaveDef:
	var w := WaveDef.new()
	w.time = at
	w.enemy = DART
	w.count = 4
	w.interval = 0.3
	w.formation = formation
	w.y = 0.5
	return w


func _option(id: StringName, enemy: EnemyDef, tag_index: int) -> RouteOptionDef:
	var o := RouteOptionDef.new()
	o.id = id
	o.label_key = "route.test.%s" % String(id)
	var w := _wave(5.0)
	w.enemy = enemy
	o.waves = [w]
	o.extra_layers = [_layer(StringName("layer_%d" % tag_index), 0.5 + float(tag_index) * 0.1)]
	o.movement_tag = StringName("movement_%d" % tag_index)
	o.hazard_tag = StringName("hazard_%d" % tag_index)
	o.weapon_tag = StringName("weapon_%d" % tag_index)
	o.reward_tag = StringName("reward_%d" % tag_index)
	o.objective_tag = StringName("objective_%d" % tag_index)
	o.camera_preset_tag = StringName("camera_%d" % tag_index)
	o.audio_atmosphere_tag = StringName("audio_%d" % tag_index)
	return o


func _valid_branch() -> RouteBranchDef:
	var b := RouteBranchDef.new()
	b.id = &"test_fork"
	b.entry_segment_index = 0
	b.trigger_distance = 1024.0
	b.signage_lead_distance = 384.0
	b.rejoin_segment = 2
	b.checkpoint_id = &"test_checkpoint"
	b.options = [
		_option(&"opt_a", DART, 0),
		_option(&"opt_b", WEAVER, 1),
		_option(&"opt_c", SPINNER, 2),
	]
	return b


func _errors_mention(errors: PackedStringArray, needle: String) -> bool:
	for e in errors:
		if e.to_lower().contains(needle):
			return true
	return false


func test_branch_resources_load_and_validate() -> void:
	var branch := load(ROUTE_PATH) as RouteBranchDef
	assert_not_null(branch, "neon reef fork resource loads")
	var track := load(TRACK_PATH) as LevelTrackDef
	assert_not_null(track)
	assert_eq(branch.id, &"neon_reef_fork_a")
	assert_eq(branch.options.size(), 3, "three authored options")
	assert_eq(branch.options[0].id, &"upper_atmospheric")
	assert_eq(branch.options[1].id, &"maintenance_tunnel")
	assert_eq(branch.options[2].id, &"storm_conduit_reflection")
	assert_gt(branch.signage_lead_distance, 0.0)
	assert_lt(branch.signage_distance(), branch.trigger_distance, "signage precedes trigger")
	assert_gte(branch.signage_distance(), 0.0)
	for opt in branch.options:
		assert_ne(opt.label_key, "", "label key present")
		assert_false(opt.waves.is_empty(), "enemy set references waves")
		for w in opt.waves:
			assert_not_null(w.enemy, "wave references an enemy")
			assert_true(ResourceLoader.exists(w.enemy.resource_path), "enemy resource exists")
		for l in opt.extra_layers:
			assert_not_null(l, "extra layer present")
	var errors := RouteBranchValidator.validate(branch, track)
	assert_eq(errors, PackedStringArray(), "authored route validates against level 1 track")
	assert_not_null(branch.pick_option(SeededRng.new(1)))


func test_option_choice_is_deterministic_for_a_seed() -> void:
	var branch := load(ROUTE_PATH) as RouteBranchDef
	var first := branch.pick_option(SeededRng.new(4242))
	var second := branch.pick_option(SeededRng.new(4242))
	assert_not_null(first)
	assert_not_null(second)
	assert_eq(first.id, second.id, "same seed picks the same option")
	var index_a := branch.pick_option_index(SeededRng.new(77))
	var index_b := branch.pick_option_index(SeededRng.new(77))
	assert_eq(index_a, index_b, "same seed picks the same index")
	assert_between(index_a, 0, branch.options.size() - 1)
	var seq_a: Array[StringName] = []
	var seq_b: Array[StringName] = []
	var rng_a := SeededRng.new(9001)
	var rng_b := SeededRng.new(9001)
	for i in 12:
		seq_a.append(branch.pick_option(rng_a).id)
		seq_b.append(branch.pick_option(rng_b).id)
	assert_eq(seq_a, seq_b, "repeated draws with the same seed match")
	var seen := {}
	for seed in range(1, 40):
		var chosen := branch.pick_option(SeededRng.new(seed))
		assert_not_null(chosen)
		assert_true(branch.options.has(chosen))
		seen[chosen.id] = true
	assert_true(seen.size() >= 2, "seeded choice reaches more than one option")
	var zero_rng := SeededRng.new(5)
	var zero_branch := _valid_branch()
	zero_branch.options[0].weight = 0.0
	assert_ne(zero_branch.pick_option(zero_rng).id, &"opt_a", "zero-weight option is not picked")


func test_validator_rejects_unreachable_exit_and_unsafe_spawn() -> void:
	var track := _synthetic_track()
	var branch := _valid_branch()
	assert_eq(RouteBranchValidator.validate(branch, track), PackedStringArray(), "synthetic baseline is valid")

	branch.rejoin_segment = 99
	var errors := RouteBranchValidator.validate(branch, track)
	assert_gt(errors.size(), 0, "out-of-range rejoin is rejected")
	assert_true(_errors_mention(errors, "exit"), "error names the exit")
	branch.rejoin_segment = 0
	errors = RouteBranchValidator.validate(branch, track)
	assert_true(_errors_mention(errors, "exit"), "rejoin at the entry segment is unreachable")
	branch.rejoin_segment = 2

	branch.options[0].exit_segment = -2
	errors = RouteBranchValidator.validate(branch, track)
	assert_true(_errors_mention(errors, "exit"), "negative explicit exit is rejected")
	branch.options[0].exit_segment = -1

	branch.options[0].ends_route = true
	errors = RouteBranchValidator.validate(branch, track)
	assert_true(_errors_mention(errors, "end"), "route end must land on the final segment")
	branch.options[0].ends_route = false
	assert_eq(RouteBranchValidator.validate(branch, track), PackedStringArray())

	branch.options[0].waves.append(_wave(0.0, WaveDef.Formation.PINCER))
	errors = RouteBranchValidator.validate(branch, track)
	assert_gt(errors.size(), 0, "pincer spawn at the transition is unsafe")
	assert_true(_errors_mention(errors, "spawn"), "error names the spawn")
	assert_true(_errors_mention(errors, "lane"), "error names the entry lane")
	branch.options[0].waves.remove_at(branch.options[0].waves.size() - 1)
	assert_eq(RouteBranchValidator.validate(branch, track), PackedStringArray())

	branch.signage_lead_distance = 32.0
	errors = RouteBranchValidator.validate(branch, track)
	assert_true(_errors_mention(errors, "signage"), "short signage lead is rejected")