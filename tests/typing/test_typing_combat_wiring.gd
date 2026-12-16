extends GutTest

const LAYOUT: PowerBarDef = preload("res://data/power_bar/classic.tres")
const COMMON_BANK: WordBankDef = preload("res://data/typing/words/common.tres")
const COMBAT_BANK: WordBankDef = preload("res://data/typing/combat_words/neon_reef.tres")
const COMBAT_SEGMENT: TypingSegmentDef = preload("res://data/typing/segments/neon_reef_combat.tres")
const DART: EnemyDef = preload("res://data/enemies/dart.tres")
const TMP_PATH := "user://test_typing_combat_wiring_settings.cfg"
const TEST_WEAPON_ID: StringName = &"mirror_engine"


class QuietIntent:
	extends RefCounted

	func read(_world: WorldContext, _can_activate: bool) -> PlayerIntent:
		return PlayerIntent.new()


var _settings: Settings
var _old_path: String
var _old_difficulty: int
var _old_segments: bool
var _old_speed: float
var _had_test_weapon := false
var _old_test_weapon: WeaponDef


func before_each() -> void:
	_settings = Settings.instance()
	_old_path = _settings.path
	_old_difficulty = _settings.typing_difficulty
	_old_segments = _settings.typing_segments_enabled
	_old_speed = _settings.typing_speed_scale
	_settings.path = TMP_PATH
	if FileAccess.file_exists(TMP_PATH):
		DirAccess.remove_absolute(TMP_PATH)
	_settings.typing_difficulty = 2
	_settings.typing_segments_enabled = true
	_settings.typing_speed_scale = 1.0
	_had_test_weapon = false
	_old_test_weapon = null


func after_each() -> void:
	if _had_test_weapon:
		WeaponLibrary._by_id[TEST_WEAPON_ID] = _old_test_weapon
	else:
		WeaponLibrary._by_id.erase(TEST_WEAPON_ID)
	_settings.typing_difficulty = _old_difficulty
	_settings.typing_segments_enabled = _old_segments
	_settings.typing_speed_scale = _old_speed
	_settings.path = _old_path
	if FileAccess.file_exists(TMP_PATH):
		DirAccess.remove_absolute(TMP_PATH)


func _segment(bank: WordBankDef, combat: bool) -> TypingSegmentDef:
	var segment := TypingSegmentDef.new()
	segment.id = &"combat_wiring_test" if combat else &"default_wiring_test"
	segment.trigger = TypingSegmentDef.Trigger.TIME
	segment.at_time = 0.0
	segment.duration = 12.0
	segment.word_bank = bank
	segment.roster = [DART] as Array[EnemyDef]
	segment.max_live_words = 4
	segment.glyph_shot_rate = 0.0
	segment.set_meta(TypingCombatBridge.ENABLED_META, combat)
	return segment


func _make_world(segment: TypingSegmentDef, seed := 1234) -> GameWorld:
	var stage := StageDef.new()
	stage.id = &"typing_combat_wiring_test"
	stage.display_name = "Typing Combat Wiring Test"
	stage.duration = 30.0
	stage.scroll_speed = 0.0
	stage.typing_segments = [segment] as Array[TypingSegmentDef]
	var world := add_child_autofree(GameWorld.new()) as GameWorld
	world.set_physics_process(false)
	var rules := RuleSet.new()
	world.setup_run(LAYOUT, rules, 3, QuietIntent.new())
	world.begin_sector(stage, rules, SeededRng.new(seed), 0)
	assert_true(world.typing.begin_practice(segment), "the practice segment starts")
	return world


func _type_target(world: GameWorld, target_id: int, hold := 0.0, mistakes := 0) -> void:
	var engine := world.typing.engine()
	var word := engine.text(target_id)
	assert_false(word.is_empty(), "the target has a word")
	if word.is_empty():
		return
	engine.feed(word.substr(0, 1))
	for i in mini(mistakes, maxi(0, word.length() - 1)):
		var expected := engine.remaining(target_id).substr(0, 1)
		engine.feed("x" if expected != "x" else "y")
	world.typing._elapsed += hold
	for i in range(1, word.length()):
		engine.feed(word.substr(i, 1))


func _install_mirror_solar_build(world: GameWorld) -> void:
	_had_test_weapon = WeaponLibrary._by_id.has(TEST_WEAPON_ID)
	_old_test_weapon = WeaponLibrary._by_id.get(TEST_WEAPON_ID) as WeaponDef
	var weapon := WeaponDef.new()
	weapon.id = TEST_WEAPON_ID
	weapon.display_name = "Mirror Engine Test"
	weapon.essence = &"solar"
	WeaponLibrary._by_id[TEST_WEAPON_ID] = weapon
	world.controller.receiver.bar.rules.values["shot_weapon"] = String(TEST_WEAPON_ID)


func test_default_segments_behave_exactly_as_before() -> void:
	var segment := _segment(COMMON_BANK, false)
	var world := _make_world(segment, 4321)
	var expected_rng := SeededRng.new(4321).child("typing")
	var profile := TypingSettings.profile()
	var outcomes: Array[Dictionary] = []
	var on_outcome := func(payload: Dictionary) -> void: outcomes.append(payload)
	world.typing.combat_outcome.connect(on_outcome)
	var actual_words := PackedStringArray()
	for i in 8:
		var actual := world.typing._pick_word()
		var expected := COMMON_BANK.pick(
			expected_rng, profile.min_word_len, profile.max_word_len, PackedStringArray()
		)
		assert_eq(actual, expected, "legacy word pick %d is unchanged" % i)
		actual_words.append(actual)
	assert_eq(
		world.typing._rng.randi_range(0, 100000),
		expected_rng.randi_range(0, 100000),
		"the legacy RNG stream has the same next draw"
	)
	assert_false(world.typing._combat_bridge.active(), "default segments do not opt in")
	var engine := world.typing.engine()
	var target_id := engine.add_target(actual_words[0], 0.0)
	_type_target(world, target_id)
	var stats: Dictionary = world.typing.stats()
	assert_eq(int(stats.words), 1, "normal completion still counts one word")
	assert_eq(engine.combo, 1, "normal completion still grants one combo")
	assert_eq(world.typing.mult_bonus, 0.0, "normal rewards are unchanged")
	assert_true(outcomes.is_empty(), "default completion emits no combat outcome")
	world.typing.combat_outcome.disconnect(on_outcome)


func test_combat_segment_uses_rules_for_picks_and_outcomes() -> void:
	var segment := COMBAT_SEGMENT.duplicate(true) as TypingSegmentDef
	assert_eq(segment.validate(), PackedStringArray(), "the shipped combat segment validates")
	assert_true(TypingCombatBridge.enabled(segment), "the shipped segment opts in through metadata")
	for path in [
		"res://data/typing/combat_words/neon_reef.tres",
		"res://data/typing/combat_words/iron_lattice.tres",
		"res://data/typing/combat_words/crimson_vein.tres",
		"res://data/typing/combat_words/cel_shock.tres",
		"res://data/typing/combat_words/hive_forge.tres",
	]:
		var bank := load(path) as WordBankDef
		assert_not_null(bank, "%s loads" % path)
		if bank == null:
			continue
		var sets: Dictionary = bank.get_meta(TypingCombatBridge.WORD_SETS_META, {})
		assert_eq(sets.size(), 7, "%s defines all seven outcome sets" % bank.id)
		for kind in TypingCombatBridge.OUTCOME_CYCLE:
			assert_true(sets.has(kind), "%s defines %s" % [bank.id, kind])
			for word in sets.get(kind, PackedStringArray()):
				assert_true(bank.words.has(word), "%s includes %s" % [bank.id, word])
		for kind in ["REFLECT", "CHARGE"]:
			var openings: Dictionary = {}
			for word in sets.get(kind, PackedStringArray()):
				var opening := String(word).substr(0, 1)
				assert_false(openings.has(opening), "%s %s openings are unique" % [bank.id, kind])
				openings[opening] = true
	var world := _make_world(segment, 77)
	var engine := world.typing.engine()
	var openings: Dictionary = {}
	for i in 4:
		var word := world.typing._pick_word()
		assert_false(word.is_empty(), "combat pick %d finds a word" % i)
		var opening := word.substr(0, 1)
		assert_false(openings.has(opening), "combat picks avoid shared opening letters")
		openings[opening] = true
		assert_gte(engine.add_target(word, 0.0), 0, "the unique-opening target is accepted")
	for target_id in engine.targets():
		engine.remove_target(int(target_id))
	var outcomes: Array[Dictionary] = []
	var on_outcome := func(payload: Dictionary) -> void: outcomes.append(payload.duplicate(true))
	world.typing.combat_outcome.connect(on_outcome)
	var words := ["mirror", "charge", "beat", "link", "core", "fork", "calm"]
	var kinds := ["REFLECT", "CHARGE", "PRIORITY", "CHAIN", "WEAKPOINT", "BRANCH", "RECOVERY"]
	for i in words.size():
		var target_id := engine.add_target(words[i], 0.0)
		assert_gte(target_id, 0, "outcome target %s is live" % words[i])
		_type_target(world, target_id, 0.3)
	assert_eq(outcomes.size(), kinds.size(), "every mapped completion emits one outcome")
	for i in mini(outcomes.size(), kinds.size()):
		assert_eq(outcomes[i]["kind_name"], kinds[i], "%s uses its combat rule" % words[i])
		assert_eq(outcomes[i]["word"], words[i], "the payload names the completed word")
		assert_eq(outcomes[i]["segment_id"], segment.id, "the payload names its segment")
	assert_eq(outcomes[5]["route_option"], &"reef_downbeat", "branch reads the segment route option")
	assert_eq(int(outcomes[3]["chain_depth"]), 4, "chain uses the segment option and rule cap")
	world.typing.combat_outcome.disconnect(on_outcome)


func test_reflect_and_charge_words_emit_build_aware_events() -> void:
	var segment := COMBAT_SEGMENT.duplicate(true) as TypingSegmentDef
	var world := _make_world(segment, 88)
	_install_mirror_solar_build(world)
	var outcomes: Array[Dictionary] = []
	var on_outcome := func(payload: Dictionary) -> void: outcomes.append(payload.duplicate(true))
	world.typing.combat_outcome.connect(on_outcome)
	var engine := world.typing.engine()
	var reflect_id := engine.add_target("mirror", 0.0)
	_type_target(world, reflect_id, 0.3)
	var charge_id := engine.add_target("charge", 0.0)
	_type_target(world, charge_id, 0.3)
	assert_eq(outcomes.size(), 2, "reflect and charge each emit an event")
	if outcomes.size() == 2:
		var reflect := outcomes[0]
		assert_eq(reflect["kind_name"], "REFLECT")
		assert_eq(reflect["weapon_id"], TEST_WEAPON_ID, "the event carries the live weapon id")
		assert_eq(reflect["element"], "solar", "the event carries the weapon element")
		assert_eq(reflect["archetype"], "mirror_engine", "the event carries the archetype")
		assert_almost_eq(float(reflect["damage_mult"]), 1.25, 0.0001, "solar modifies damage")
		assert_eq(int(reflect["redirects"]), 2, "Mirror Engine adds a reflect redirect")
		assert_almost_eq(float(reflect["reflected_energy"]), 40.0, 0.0001)
		var charge := outcomes[1]
		assert_eq(charge["kind_name"], "CHARGE")
		assert_eq(charge["weapon_id"], TEST_WEAPON_ID)
		assert_eq(charge["element"], "solar")
		assert_eq(int(charge["charge_stage"]), 2, "solar adds a stage to the timed charge")
		assert_almost_eq(float(charge["time_s"]), 0.3, 0.0001, "charge uses per-word typing time")
	world.typing.combat_outcome.disconnect(on_outcome)


func test_grace_typo_and_recovery_words_follow_options() -> void:
	var forgiving_world := _make_world(COMBAT_SEGMENT.duplicate(true) as TypingSegmentDef, 99)
	var forgiving_events: Array[Dictionary] = []
	var on_forgiving := func(payload: Dictionary) -> void: forgiving_events.append(payload.duplicate(true))
	forgiving_world.typing.combat_outcome.connect(on_forgiving)
	var forgiving_id := forgiving_world.typing.engine().add_target("mirror", 0.0)
	_type_target(forgiving_world, forgiving_id, 0.0, 1)
	assert_eq(forgiving_events.size(), 1)
	if not forgiving_events.is_empty():
		assert_eq(forgiving_events[0]["kind_name"], "REFLECT", "one default-grace typo keeps the mapped outcome")
		assert_eq(int(forgiving_events[0]["mistakes_forgiven"]), 1)
		assert_eq(int(forgiving_events[0]["penalized_mistakes"]), 0)
	assert_eq(forgiving_world.typing._combat_bridge.recovery_words_left(), 0)
	forgiving_world.typing.combat_outcome.disconnect(on_forgiving)

	var strict := COMBAT_SEGMENT.duplicate(true) as TypingSegmentDef
	strict.set_meta(TypingCombatBridge.OPTIONS_META, {"grace_typos": 0, "recovery_words": 2})
	var strict_world := _make_world(strict, 100)
	var strict_events: Array[Dictionary] = []
	var on_strict := func(payload: Dictionary) -> void: strict_events.append(payload.duplicate(true))
	strict_world.typing.combat_outcome.connect(on_strict)
	var strict_id := strict_world.typing.engine().add_target("mirror", 0.0)
	_type_target(strict_world, strict_id, 0.0, 1)
	assert_eq(strict_events.size(), 1)
	if not strict_events.is_empty():
		assert_eq(strict_events[0]["kind_name"], "RECOVERY", "a penalised typo requests recovery")
		assert_eq(strict_events[0]["requested_kind"], "REFLECT")
		assert_eq(int(strict_events[0]["grace_typos"]), 0)
		assert_eq(int(strict_events[0]["penalized_mistakes"]), 1)
		assert_true(bool(strict_events[0]["accessible"]))
		assert_eq(strict_events[0]["word_band"], [3, 5])
	for i in 2:
		var word := strict_world.typing._pick_word()
		assert_false(word.is_empty(), "recovery pick %d finds a word" % i)
		assert_between(word.length(), 3, 5, "recovery pick %d follows the outcome band" % i)
		assert_true(COMBAT_BANK.words.has(word), "recovery picks come from the segment bank")
	assert_eq(strict_world.typing._combat_bridge.recovery_words_left(), 0, "two recovery picks consume the option")
	strict_world.typing.combat_outcome.disconnect(on_strict)
