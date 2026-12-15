extends GutTest
## EVO-ENC-REFL: authored reflection lessons fire only reflectable slow shots
## after a telegraph, and the elite fan keeps a dodge lane so parrying stays
## optional. All shots go through the production PatternRunner/PatternGenerators.

const TUTOR_PATH := "res://data/enemies/mirror_tutor.tres"
const ELITE_PATH := "res://data/enemies/mirror_tutor_elite.tres"
const LOB_PATH := "res://data/patterns/mirror_tutor_lob.tres"
const VOLLEY_PATH := "res://data/patterns/mirror_tutor_volley.tres"
const LESSON_A_PATH := "res://data/formations/reflect_lesson_a.tres"
const LESSON_B_PATH := "res://data/formations/reflect_lesson_b.tres"

const TUTOR_WINDUP_MIN_S := 0.6
const ELITE_WINDUP_MIN_S := 0.45
const TUTOR_SHOT_SPEED_MAX := 140.0
const TUTOR_MOVE_SPEED_MAX := 160.0
const ELITE_VOLLEY_MIN_SHOTS := 3
const ELITE_VOLLEY_MAX_SHOTS := 5
## Half-width of the aim-line dodge lane the elite fan must keep clear (rad).
const MIN_DODGE_LANE_HALF_RAD := 0.2
const ORIGIN := Vector2(940.0, 300.0)
const TARGET := Vector2(180.0, 360.0)
const DT := 1.0 / 60.0


func _formation(path: String) -> ReflectFormationDef:
	var res := load(path) as ReflectFormationDef
	assert_not_null(res, "%s loads as a ReflectFormationDef" % path)
	return res


func _fire_shots(pattern: PatternDef, origin: Vector2, target: Vector2, seed_value: int) -> Array[Dictionary]:
	var combat := CombatSpace.new()
	var field := BulletField.new()
	field.setup(combat)
	var spawned := PatternRunner.fire(pattern, field, BulletField.Team.ENEMY, origin, target,
		0.0, 0.0, 1.0, SeededRng.new(seed_value))
	assert_eq(spawned, field.count(BulletField.Team.ENEMY),
		"PatternRunner reports every %s shot it spawned" % pattern.id)
	var out: Array[Dictionary] = []
	var pool: BulletPool = field.pools[BulletField.Team.ENEMY]
	for i in pool.count:
		var def := field.get_def(int(pool.def_index[i]))
		var vel: Vector2 = pool.vel[i]
		out.append({
			"id": String(def.id),
			"interaction": def.interaction,
			"pos": pool.pos[i],
			"vel": vel,
			"speed": vel.length(),
			"angle": vel.angle(),
		})
	field.dispose()
	field.free()
	combat.dispose()
	return out


func _first_volley_windup(def: EnemyDef) -> Dictionary:
	var combat := CombatSpace.new()
	var field := BulletField.new()
	field.setup(combat)
	var ctx := WorldContext.new()
	ctx.bullets = field
	ctx.combat = combat
	ctx.player_pos = TARGET
	ctx.rng = SeededRng.new(7)
	var emitter := Emitter.new()
	add_child_autofree(emitter)
	emitter.global_position = ORIGIN
	emitter.configure(def.patterns, def.fire_interval, def.fire_delay)
	emitter.telegraph = def.telegraph
	var clock := [0.0]
	var telegraph_at := [-1.0]
	var fired_at := [-1.0]
	emitter.telegraphed.connect(func() -> void: telegraph_at[0] = clock[0])
	for step in 600:
		clock[0] += DT
		emitter.tick(DT, ctx)
		if field.count(BulletField.Team.ENEMY) > 0 and float(fired_at[0]) < 0.0:
			fired_at[0] = clock[0]
			break
	var result := {"telegraph": float(telegraph_at[0]), "fire": float(fired_at[0])}
	field.dispose()
	field.free()
	combat.dispose()
	return result


func test_lesson_formations_fire_only_reflectable_slow_shots_after_a_windup() -> void:
	var lesson_a := _formation(LESSON_A_PATH)
	var lesson_b := _formation(LESSON_B_PATH)
	assert_not_null(lesson_a, "lesson A loads")
	assert_not_null(lesson_b, "lesson B loads")
	if lesson_a == null or lesson_b == null:
		return
	assert_true(lesson_a.count >= 2 and lesson_a.count <= 3,
		"lesson A fields 2-3 tutors, got %d" % lesson_a.count)
	assert_eq(lesson_a.enemy.id, &"mirror_tutor", "lesson A uses the tutor")
	assert_gt(lesson_a.spacing_s, 1.0, "lesson A leaves a long pause between tutors")
	assert_true(FormationSlots.SHAPES.has(lesson_a.slot_layout),
		"lesson A uses a known formation slot layout")
	assert_true(FormationSlots.SHAPES.has(lesson_b.slot_layout),
		"lesson B uses a known formation slot layout")
	assert_eq(lesson_b.escort_enemy.id, &"mirror_tutor",
		"lesson B brings tutors alongside the elite")
	assert_gte(lesson_b.escort_count, 1, "lesson B escorts at least one tutor")

	var tutor := load(TUTOR_PATH) as EnemyDef
	var lob := load(LOB_PATH) as PatternDef
	assert_not_null(tutor, "the tutor def loads")
	assert_not_null(lob, "the tutor lob pattern loads")
	if tutor == null or lob == null:
		return
	assert_gte(tutor.telegraph, TUTOR_WINDUP_MIN_S, "the tutor winds up for at least 0.6 s")
	assert_lte(absf(tutor.move.velocity.x), TUTOR_MOVE_SPEED_MAX, "the tutor moves slowly")
	assert_true(tutor.patterns.has(lob), "the tutor fires the lob pattern")
	assert_eq(lob.bullet.interaction, ProjectileClass.Kind.REFLECTABLE,
		"the lob bullet is classified reflectable")
	assert_true(lob.aimed, "the lob is aimed at the player")
	assert_lte(lob.speed, TUTOR_SHOT_SPEED_MAX, "the lob travels slowly")

	var shots := _fire_shots(lob, ORIGIN, TARGET, 5)
	assert_eq(shots.size(), 1, "the tutor lob fires a single shot")
	for row in shots:
		var def := lob.bullet
		assert_true(ProjectileClass.can_reflect(int(row["interaction"])),
			"every lesson shot is reflectable")
		assert_lte(float(row["speed"]), TUTOR_SHOT_SPEED_MAX, "lesson shots stay slow")
		assert_eq(def.interaction, int(row["interaction"]), "the shot keeps its def class")
		assert_true(Vector2(row["vel"]).dot(TARGET - ORIGIN) > 0.0,
			"the lesson shot is aimed toward the player")

	for def: EnemyDef in [tutor, lesson_b.enemy]:
		var timing := _first_volley_windup(def)
		var tel := float(timing["telegraph"])
		var fired := float(timing["fire"])
		assert_gte(tel, 0.0, "%s emits a telegraph before firing" % def.id)
		assert_gt(fired, 0.0, "%s eventually fires its first volley" % def.id)
		assert_gt(fired, tel, "%s fires only after its windup" % def.id)
		assert_gte(fired - tel, def.telegraph - DT * 1.5,
			"%s gives the full telegraph lead before the shot" % def.id)
		var volley := _fire_shots(def.patterns[0], ORIGIN, TARGET, 5)
		for row in volley:
			assert_true(ProjectileClass.can_reflect(int(row["interaction"])),
				"%s fires only reflectable shots" % def.id)


func test_elite_formation_rewards_mastery_but_leaves_a_dodge_lane() -> void:
	var lesson_b := _formation(LESSON_B_PATH)
	assert_not_null(lesson_b, "lesson B loads")
	if lesson_b == null:
		return
	var elite := load(ELITE_PATH) as EnemyDef
	var tutor := load(TUTOR_PATH) as EnemyDef
	var volley := load(VOLLEY_PATH) as PatternDef
	assert_not_null(elite, "the elite def loads")
	assert_not_null(tutor, "the tutor def loads")
	assert_not_null(volley, "the elite volley pattern loads")
	if elite == null or tutor == null or volley == null:
		return
	assert_eq(lesson_b.enemy.id, &"mirror_tutor_elite", "lesson B leads with the elite")
	assert_eq(lesson_b.escort_enemy.id, &"mirror_tutor", "lesson B layers tutors behind it")
	assert_gte(elite.telegraph, ELITE_WINDUP_MIN_S, "the elite telegraphs for at least 0.45 s")
	assert_gt(elite.hp, tutor.hp, "the elite rewards mastery with a tougher target")
	assert_gt(elite.points, tutor.points, "the elite scores more than a tutor")
	assert_true(elite.patterns.has(volley), "the elite fires the gap-fan volley")
	assert_eq(volley.bullet.interaction, ProjectileClass.Kind.REFLECTABLE,
		"the elite fan uses a reflectable bullet")

	var shots := _fire_shots(volley, ORIGIN, TARGET, 9)
	assert_gte(shots.size(), ELITE_VOLLEY_MIN_SHOTS, "the elite fan fires 3-5 shots")
	assert_lte(shots.size(), ELITE_VOLLEY_MAX_SHOTS, "the elite fan fires at most 5 shots")
	var aim_angle := (TARGET - ORIGIN).angle()
	var nearest_aim_offset := PI
	var left := 0
	var right := 0
	for row in shots:
		assert_true(ProjectileClass.can_reflect(int(row["interaction"])),
			"every elite fan shot is reflectable")
		var angle := float(row["angle"])
		var offset := angle_difference(aim_angle, angle)
		nearest_aim_offset = minf(nearest_aim_offset, absf(offset))
		if offset < 0.0:
			left += 1
		elif offset > 0.0:
			right += 1
	assert_gt(left, 0, "the elite fan has a shot on the left of the aim line")
	assert_gt(right, 0, "the elite fan has a shot on the right of the aim line")
	assert_gte(nearest_aim_offset, MIN_DODGE_LANE_HALF_RAD,
		"the elite fan keeps an open dodge lane around the aim line")


func test_formations_are_deterministic_for_a_seed() -> void:
	var lesson_a := _formation(LESSON_A_PATH)
	var lesson_b := _formation(LESSON_B_PATH)
	assert_not_null(lesson_a, "lesson A loads")
	assert_not_null(lesson_b, "lesson B loads")
	if lesson_a == null or lesson_b == null:
		return
	var patterns: Array[PatternDef] = []
	for def: EnemyDef in [lesson_a.enemy, lesson_b.enemy, lesson_b.escort_enemy]:
		if def == null:
			continue
		for pattern in def.patterns:
			if pattern != null and not patterns.has(pattern):
				patterns.append(pattern)
	assert_gt(patterns.size(), 0, "the lessons fire at least one pattern")
	for pattern in patterns:
		for seed_value in [3, 99]:
			var first := _fire_shots(pattern, ORIGIN, TARGET, seed_value)
			var second := _fire_shots(pattern, ORIGIN, TARGET, seed_value)
			assert_eq(first.size(), second.size(),
				"%s spawns the same shot count for seed %d" % [pattern.id, seed_value])
			assert_eq(first, second,
				"%s replays an identical shot list for seed %d" % [pattern.id, seed_value])
