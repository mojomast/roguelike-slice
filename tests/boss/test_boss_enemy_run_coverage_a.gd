extends GutTest
## TST-23: coverage for headless-safe resource definitions under src/boss,
## src/enemies and src/bullets that carry no dedicated unit test of their own.
## These assert the shipped defaults so a stray edit to a def is caught here.


func test_coverage_file_loads_and_runs() -> void:
	assert_true(true)


func test_boss_def_defaults() -> void:
	var def := BossDef.new()
	assert_eq(def.id, &"")
	assert_eq(def.sprite_key, "boss_core_warden")
	assert_eq(def.core_sprite_key, "boss_core_warden_core")
	assert_eq(def.size, Vector2(256, 192))
	assert_almost_eq(def.hp, 260.0, 0.001)
	assert_eq(def.points, 20000)
	assert_eq(def.core_offset, Vector2(-40, 0))
	assert_almost_eq(def.core_radius, 22.0, 0.001)
	assert_almost_eq(def.core_damage_mult, 1.0, 0.001)
	assert_eq(def.hull_circles.size(), 0)
	assert_eq(def.enter_from, Vector2(1500, 360))
	assert_eq(def.phases.size(), 0)
	assert_eq(def.gun_offsets, [Vector2(-60, 0)] as Array[Vector2])
	assert_eq(def.parts.size(), 0)
	assert_eq(def.phase_vfx, &"boss_phase")
	assert_eq(def.death_vfx, &"explode_boss")
	assert_eq(def.hit_vfx, &"hit_spark")
	assert_almost_eq(def.hit_flash, 0.3, 0.001)


func test_boss_def_stores_parts_and_phases() -> void:
	var def := BossDef.new()
	var part := BossPartDef.new()
	part.id = &"arm"
	var phase := BossPhaseDef.new()
	phase.display_name = "Enrage"
	def.parts.append(part)
	def.phases.append(phase)
	def.hull_circles.append(Vector3(1.0, 2.0, 3.0))
	assert_eq(def.parts.size(), 1)
	assert_eq(def.parts[0].id, &"arm")
	assert_eq(def.phases.size(), 1)
	assert_eq(def.phases[0].display_name, "Enrage")
	assert_eq(def.hull_circles, [Vector3(1.0, 2.0, 3.0)] as Array[Vector3])


func test_boss_def_duplicate_round_trips_values() -> void:
	var def := BossDef.new()
	def.id = &"round_trip"
	def.hp = 123.0
	def.hit_flash = 0.75
	var copy := def.duplicate() as BossDef
	assert_not_null(copy)
	assert_eq(copy.id, &"round_trip")
	assert_almost_eq(copy.hp, 123.0, 0.001)
	assert_almost_eq(copy.hit_flash, 0.75, 0.001)


func test_boss_part_def_defaults() -> void:
	var part := BossPartDef.new()
	assert_eq(part.id, &"")
	assert_eq(part.offset, Vector2.ZERO)
	assert_almost_eq(part.hp, 60.0, 0.001)
	assert_almost_eq(part.hitbox_radius, 28.0, 0.001)
	assert_eq(part.patterns.size(), 0)
	assert_false(part.armored)
	assert_false(part.exposes_core)
	assert_eq(part.death_vfx, &"explode_medium")
	assert_eq(part.art_key, "enemy_spinner")
	assert_eq(part.art_size, Vector2(56, 56))
	assert_almost_eq(part.fire_interval, 1.2, 0.001)
	assert_almost_eq(part.telegraph, 0.0, 0.001)


func test_boss_part_def_duplicate_round_trips_values() -> void:
	var part := BossPartDef.new()
	part.id = &"plating"
	part.hp = 99.0
	part.armored = true
	part.exposes_core = true
	var copy := part.duplicate() as BossPartDef
	assert_not_null(copy)
	assert_eq(copy.id, &"plating")
	assert_almost_eq(copy.hp, 99.0, 0.001)
	assert_true(copy.armored)
	assert_true(copy.exposes_core)


func test_boss_phase_def_defaults() -> void:
	var phase := BossPhaseDef.new()
	assert_eq(phase.display_name, "Phase")
	assert_almost_eq(phase.starts_below, 1.0, 0.001)
	assert_null(phase.move)
	assert_eq(phase.patterns.size(), 0)
	assert_almost_eq(phase.fire_interval, 1.2, 0.001)
	assert_almost_eq(phase.telegraph, 0.3, 0.001)
	assert_almost_eq(phase.beam_interval, 0.0, 0.001)
	assert_almost_eq(phase.beam_warning, 0.9, 0.001)
	assert_almost_eq(phase.beam_duration, 1.1, 0.001)
	assert_almost_eq(phase.beam_width, 34.0, 0.001)
	assert_eq(phase.beam_count, 1)
	assert_almost_eq(phase.beam_spacing, 140.0, 0.001)
	assert_almost_eq(phase.entrance_time, 1.2, 0.001)
	assert_almost_eq(phase.retreat_time, 1.2, 0.001)
	assert_almost_eq(phase.death_time, 1.5, 0.001)
	assert_eq(phase.death_explosions, 6)
	assert_eq(phase.death_vfx_ids, [&"explode_small", &"explode_medium"] as Array[StringName])


func test_boss_phase_def_duplicate_round_trips_values() -> void:
	var phase := BossPhaseDef.new()
	phase.display_name = "Final"
	phase.starts_below = 0.25
	phase.beam_count = 3
	var copy := phase.duplicate() as BossPhaseDef
	assert_not_null(copy)
	assert_eq(copy.display_name, "Final")
	assert_almost_eq(copy.starts_below, 0.25, 0.001)
	assert_eq(copy.beam_count, 3)


func test_enemy_def_defaults() -> void:
	var def := EnemyDef.new()
	assert_eq(def.id, &"")
	assert_eq(def.sprite_key, "enemy_dart")
	assert_eq(def.size, Vector2(40, 28))
	assert_eq(def.tint, Color.WHITE)
	assert_true(def.flip)
	assert_almost_eq(def.hp, 1.0, 0.001)
	assert_almost_eq(def.hitbox_radius, 14.0, 0.001)
	assert_eq(def.points, 100)
	assert_null(def.move)
	assert_eq(def.patterns.size(), 0)
	assert_null(def.death_pattern)
	assert_null(def.death_spawn)
	assert_eq(def.death_spawn_count, 0)
	assert_almost_eq(def.death_spawn_spread, 24.0, 0.001)
	assert_almost_eq(def.fire_interval, 1.6, 0.001)
	assert_almost_eq(def.fire_delay, 0.6, 0.001)
	assert_almost_eq(def.telegraph, 0.0, 0.001)
	assert_null(def.drop)
	assert_eq(def.spawn_id, &"")
	assert_almost_eq(def.spawn_interval, 0.0, 0.001)
	assert_eq(def.spawn_max, 0)
	assert_eq(def.death_vfx, &"explode_small")
	assert_eq(def.hit_vfx, &"hit_spark")
	assert_almost_eq(def.front_shield_arc, 0.0, 0.001)
	assert_eq(def.front_shield_spark, &"hit_spark")
	assert_almost_eq(def.hit_flash, 1.0, 0.001)
	assert_null(def.scene)


func test_enemy_def_round_trips_shield_and_spawn_fields() -> void:
	var def := EnemyDef.new()
	def.id = &"shielded"
	def.front_shield_arc = 120.0
	def.spawn_id = &"spawnling"
	def.spawn_max = 4
	var copy := def.duplicate() as EnemyDef
	assert_not_null(copy)
	assert_eq(copy.id, &"shielded")
	assert_almost_eq(copy.front_shield_arc, 120.0, 0.001)
	assert_eq(copy.spawn_id, &"spawnling")
	assert_eq(copy.spawn_max, 4)


func test_bullet_def_defaults() -> void:
	var def := BulletDef.new()
	assert_eq(def.id, &"")
	assert_almost_eq(def.radius, 4.0, 0.001)
	assert_eq(def.visual_size, Vector2(12, 12))
	assert_eq(def.sprite_key, "bullet_enemy_round")
	assert_eq(def.color, Color(1.0, 0.3, 0.75))
	assert_null(def.material)
	assert_almost_eq(def.damage, 1.0, 0.001)
	assert_false(def.pierce)
	assert_almost_eq(def.lifetime, 6.0, 0.001)
	assert_almost_eq(def.accel, 0.0, 0.001)
	assert_almost_eq(def.turn_rate, 0.0, 0.001)
	assert_almost_eq(def.min_speed, 40.0, 0.001)
	assert_eq(def.hit_vfx, &"hit_spark")
	assert_true(def.grazeable)
	assert_almost_eq(def.wave_amplitude, 0.0, 0.001)
	assert_almost_eq(def.wave_frequency, 0.0, 0.001)
	assert_almost_eq(def.wave_phase, 0.0, 0.001)
	assert_almost_eq(def.wave_phase_step, 0.0, 0.001)


func test_bullet_def_duplicate_round_trips_values() -> void:
	var def := BulletDef.new()
	def.id = &"piercer"
	def.damage = 3.5
	def.pierce = true
	def.lifetime = 2.0
	var copy := def.duplicate() as BulletDef
	assert_not_null(copy)
	assert_eq(copy.id, &"piercer")
	assert_almost_eq(copy.damage, 3.5, 0.001)
	assert_true(copy.pierce)
	assert_almost_eq(copy.lifetime, 2.0, 0.001)


func test_pattern_def_defaults() -> void:
	var pattern := PatternDef.new()
	assert_eq(pattern.id, &"")
	assert_null(pattern.bullet)
	assert_eq(pattern.shape, PatternDef.Shape.SINGLE)
	assert_eq(pattern.count, 1)
	assert_almost_eq(pattern.spread_deg, 30.0, 0.001)
	assert_almost_eq(pattern.speed, 220.0, 0.001)
	assert_almost_eq(pattern.speed_step, 0.0, 0.001)
	assert_almost_eq(pattern.angle_deg, 180.0, 0.001)
	assert_false(pattern.aimed)
	assert_almost_eq(pattern.spin_deg, 0.0, 0.001)
	assert_eq(pattern.bursts, 1)
	assert_almost_eq(pattern.burst_gap, 0.08, 0.001)
	assert_eq(pattern.offset, Vector2.ZERO)
	assert_almost_eq(pattern.rank_count, 0.0, 0.001)
	assert_almost_eq(pattern.rank_speed, 0.0, 0.001)


func test_pattern_def_bullets_at_rank_clamps_to_one() -> void:
	var pattern := PatternDef.new()
	pattern.count = 1
	pattern.rank_count = -1.0
	assert_eq(pattern.bullets_at_rank(5.0), 1, "negative rank scaling never drops below one bullet")


func test_pattern_def_speed_at_rank_scales_speed() -> void:
	var pattern := PatternDef.new()
	pattern.speed = 200.0
	pattern.rank_speed = 0.5
	assert_almost_eq(pattern.speed_at_rank(0.0), 200.0, 0.001)
	assert_almost_eq(pattern.speed_at_rank(2.0), 400.0, 0.001)
