extends GutTest
## TST-3 data lint for levels 4 and 5. Guards the shipped data before it
## reaches the camera: every enemy and boss a stage references loads and
## builds, every declared enemy pattern is present and valid, every level 4/5
## boss keeps at least two phases with valid parts, and both eight-segment
## tracks name four layers with distinct texture paths.
##
## Contact enemies (Windup Toy, Crayon Sprinter, Forge Drone, Gear Grinder)
## legitimately declare no patterns, so an empty pattern list is accepted;
## every pattern an enemy or boss does declare must be present and valid.
## Sprite files are deliberately not checked here: the art tickets own them.

const ENEMIES_DIR := "res://data/enemies"
const STAGE_PATHS: Array[String] = [
	"res://data/stages/stage_4.tres",
	"res://data/stages/stage_5.tres",
]
const LEVEL_ENEMY_IDS: Array[String] = [
	"rubber_drone", "ink_blot", "windup_toy", "paint_can", "comic_bubble",
	"balloon_bomber", "jelly_blob", "crayon_sprinter", "stamp_press",
	"piston_crawler", "sinew_whip", "chrome_wasp", "nerve_spitter",
	"bone_turret", "forge_drone", "coolant_leech", "rivet_mine", "gear_grinder",
]
const LEVEL_BOSS_PATHS: Array[String] = [
	"res://data/bosses/windup_giant.tres",
	"res://data/bosses/ink_tyrant.tres",
	"res://data/bosses/hive_guardian.tres",
	"res://data/bosses/forge_core.tres",
]
const TRACK_PATHS: Array[String] = [
	"res://data/levels/tracks/level_4_track.tres",
	"res://data/levels/tracks/level_5_track.tres",
]
const SEGMENTS_PER_TRACK := 8
const LAYERS_PER_SEGMENT := 4


func test_level_4_5_stages_reference_existing_enemies_and_bosses() -> void:
	for path: String in STAGE_PATHS:
		var stage := load(path) as StageDef
		assert_not_null(stage, "%s loads" % path)
		if stage == null:
			continue
		assert_gt(stage.waves.size(), 0, "%s has waves" % stage.id)

		var enemies := {}
		for i in stage.waves.size():
			var wave: WaveDef = stage.waves[i]
			assert_not_null(wave, "%s wave %d is present" % [stage.id, i])
			if wave == null:
				continue
			assert_not_null(wave.enemy, "%s wave %d names an enemy" % [stage.id, i])
			if wave.enemy == null:
				continue
			_assert_resource_on_disk(wave.enemy,
				"%s wave %d enemy" % [stage.id, i])
			enemies[wave.enemy.id] = wave.enemy
		assert_gt(enemies.size(), 0, "%s references at least one enemy" % stage.id)
		for enemy_id: StringName in enemies:
			_assert_enemy_builds(enemies[enemy_id] as EnemyDef)

		assert_not_null(stage.boss, "%s names a boss" % stage.id)
		if stage.boss != null:
			_assert_resource_on_disk(stage.boss, "%s boss" % stage.id)
			_assert_boss_builds(stage.boss, "%s boss" % stage.id)
		if stage.mid_boss != null:
			_assert_resource_on_disk(stage.mid_boss, "%s mid-boss" % stage.id)
			_assert_boss_builds(stage.mid_boss, "%s mid-boss" % stage.id)


func test_level_4_5_enemy_patterns_exist() -> void:
	var checked := 0
	var pattern_count := 0
	for enemy_id: String in LEVEL_ENEMY_IDS:
		var path := ENEMIES_DIR.path_join(enemy_id + ".tres")
		if not ResourceLoader.exists(path):
			continue
		var def := load(path) as EnemyDef
		assert_not_null(def, "enemy %s loads" % enemy_id)
		if def == null:
			continue
		checked += 1
		assert_eq(String(def.id), enemy_id, "enemy %s keeps its id" % enemy_id)
		assert_not_null(def.move, "enemy %s has a move recipe" % enemy_id)

		var patterns: Array[PatternDef] = []
		patterns.append_array(def.patterns)
		if def.death_pattern != null:
			patterns.append(def.death_pattern)
		for i in patterns.size():
			_assert_pattern_valid(patterns[i],
				"%s pattern %d" % [enemy_id, i])
			pattern_count += 1

	assert_gt(checked, 0, "at least one level 4/5 enemy exists")
	assert_gt(pattern_count, 0, "the level 4/5 enemy set declares patterns")


func test_level_4_5_boss_parts_and_phases_are_valid() -> void:
	var checked := 0
	for path: String in LEVEL_BOSS_PATHS:
		var def := load(path) as BossDef
		assert_not_null(def, "%s loads" % path)
		if def == null:
			continue
		checked += 1
		assert_gte(def.phases.size(), 2, "%s has at least two phases" % def.id)
		assert_almost_eq(def.phases[0].starts_below, 1.0, 0.001,
			"%s opens with a full-health phase" % def.id)

		for i in def.phases.size():
			var phase: BossPhaseDef = def.phases[i]
			assert_not_null(phase, "%s phase %d is present" % [def.id, i])
			if phase == null:
				continue
			assert_false(phase.display_name.is_empty(),
				"%s phase %d names itself" % [def.id, i])
			assert_not_null(phase.move, "%s phase %d has a move" % [def.id, i])
			assert_gt(phase.fire_interval, 0.0,
				"%s phase %d fires on an interval" % [def.id, i])
			assert_gt(phase.patterns.size(), 0,
				"%s phase %d declares a pattern" % [def.id, i])
			for j in phase.patterns.size():
				_assert_pattern_valid(phase.patterns[j],
					"%s phase %d pattern %d" % [def.id, i, j])

		for i in def.parts.size():
			var part: BossPartDef = def.parts[i]
			assert_not_null(part, "%s part %d is present" % [def.id, i])
			if part == null:
				continue
			assert_ne(String(part.id), "", "%s part %d has an id" % [def.id, i])
			assert_gt(part.hp, 0.0, "%s part %s has hp" % [def.id, part.id])
			assert_gt(part.hitbox_radius, 0.0,
				"%s part %s has a hurtbox radius" % [def.id, part.id])
			assert_false(part.art_key.is_empty(),
				"%s part %s names an art key" % [def.id, part.id])
			assert_gt(part.art_size.x, 0.0,
				"%s part %s has a positive art width" % [def.id, part.id])
			assert_gt(part.art_size.y, 0.0,
				"%s part %s has a positive art height" % [def.id, part.id])
			assert_gt(part.fire_interval, 0.0,
				"%s part %s fires on an interval" % [def.id, part.id])
			for j in part.patterns.size():
				_assert_pattern_valid(part.patterns[j],
					"%s part %s pattern %d" % [def.id, part.id, j])

		_assert_boss_builds(def, "%s" % def.id)

	assert_eq(checked, LEVEL_BOSS_PATHS.size(),
		"every named level 4/5 boss exists")


func test_level_4_5_track_segments_name_distinct_layers() -> void:
	for path: String in TRACK_PATHS:
		var track := load(path) as LevelTrackDef
		assert_not_null(track, "%s loads" % path)
		if track == null:
			continue
		assert_eq(track.segments.size(), SEGMENTS_PER_TRACK,
			"%s has eight segments" % track.id)
		assert_eq(track.validate(), PackedStringArray(),
			"%s validates cleanly" % track.id)

		for i in track.segments.size():
			var seg: SegmentDef = track.segments[i]
			assert_not_null(seg, "%s segment %d is present" % [track.id, i])
			if seg == null:
				continue
			var layers: Array[SegmentLayerDef] = track.layers_of(i)
			assert_eq(layers.size(), LAYERS_PER_SEGMENT,
				"segment %s names four layers" % seg.id)
			var names := {}
			var texture_paths := {}
			for layer: SegmentLayerDef in layers:
				assert_not_null(layer, "segment %s has a layer" % seg.id)
				if layer == null:
					continue
				assert_ne(String(layer.name), "",
					"segment %s has a named layer" % seg.id)
				names[layer.name] = true
				var texture_path := track.art_path(i, layer.name)
				assert_false(texture_path.is_empty(),
					"segment %s layer %s names a texture path" % [seg.id, layer.name])
				texture_paths[texture_path] = true
			assert_eq(names.size(), layers.size(),
				"segment %s layers have distinct names" % seg.id)
			assert_eq(texture_paths.size(), layers.size(),
				"segment %s layers have distinct texture paths" % seg.id)


func _assert_resource_on_disk(res: Resource, context: String) -> void:
	assert_false(res.resource_path.is_empty(), "%s has a resource path" % context)
	if not res.resource_path.is_empty():
		assert_true(ResourceLoader.exists(res.resource_path),
			"%s resource exists at %s" % [context, res.resource_path])


func _assert_pattern_valid(pattern: PatternDef, context: String) -> void:
	assert_not_null(pattern, "%s is present" % context)
	if pattern == null:
		return
	assert_ne(String(pattern.id), "", "%s has an id" % context)
	assert_not_null(pattern.bullet, "%s names a bullet" % context)
	if pattern.bullet != null:
		assert_ne(String(pattern.bullet.id), "", "%s bullet has an id" % context)
	assert_gt(pattern.count, 0, "%s fires at least one bullet" % context)
	assert_gt(pattern.speed, 0.0, "%s has a positive speed" % context)
	if not pattern.resource_path.is_empty():
		assert_true(ResourceLoader.exists(pattern.resource_path),
			"%s resource exists at %s" % [context, pattern.resource_path])


func _assert_enemy_builds(def: EnemyDef) -> void:
	var e := EnemyFactory.build(def, Vector2.ZERO)
	assert_not_null(e, "%s builds a factory entity" % def.id)
	if e == null:
		return
	assert_eq(e.entity_id, def.id, "%s builds with its id" % def.id)
	assert_eq(e.def, def, "%s keeps its def" % def.id)
	e.free()


func _assert_boss_builds(def: BossDef, context: String) -> void:
	var b := BossFactory.build(def)
	assert_not_null(b, "%s builds a factory entity" % context)
	if b == null:
		return
	assert_eq(b.entity_id, def.id, "%s builds with its id" % context)
	var built_parts := 0
	for child in b.get_children():
		if child is BossPart:
			built_parts += 1
	assert_eq(built_parts, def.parts.size(),
		"%s builds every destructible part" % context)
	b.free()
