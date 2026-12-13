extends GutTest
## LVL-2 in the game world: the boss locks the scroll, terrain kills the
## player and stops shots, set pieces spawn their enemies, segment music
## cues play, and a sector without a track runs exactly as before.

const RunSim := preload("res://tests/helpers/run_sim.gd")
const TRACK_PATH := "res://data/levels/tracks/level_1_track.tres"
const SHOT := preload("res://data/bullets/player_shot.tres")

var _sim: RunSim


func after_each() -> void:
	if _sim:
		_sim.dispose()
		_sim = null
	LevelLibrary.reset()


func _world(track: LevelTrackDef) -> GameWorld:
	_sim = RunSim.new(self)
	_sim.start(7)
	_sim.world.begin_sector(RunSim.STAGE, _sim.run.rules(), _sim.run.sector_rng(), 0, track)
	return _sim.world


func _steps(world: GameWorld, n: int) -> void:
	for i in n:
		world.step(GameWorld.DT)


func test_scroll_locks_when_the_boss_spawns() -> void:
	var world := _world(load(TRACK_PATH))
	_steps(world, 60)
	assert_gt(world.track.distance, 80.0, "scrolling")
	assert_almost_eq(world.ctx.scroll_speed, 90.0, 0.01)
	var locks: Array[bool] = []
	var cb := func(on: bool) -> void: locks.append(on)
	EventBus.scroll_locked.connect(cb)
	world._spawn_boss(world.stage.boss)
	EventBus.scroll_locked.disconnect(cb)
	assert_eq(locks, [true])
	_steps(world, 150)
	assert_eq(world.ctx.scroll_speed, 0.0, "ground turrets and the backdrop stop too")
	var held := world.track.distance
	_steps(world, 120)
	assert_eq(world.track.distance, held)


func test_full_track_sector_ends_with_the_boss_in_the_arena() -> void:
	var t: LevelTrackDef = load(TRACK_PATH)
	var world := _world(t)
	var spawned_at := [-1.0]
	var cb := func(_n: String) -> void: spawned_at[0] = world.track.distance
	EventBus.boss_spawned.connect(cb)
	var segments: Array[int] = []
	var seg_cb := func(i: int, _id: StringName, _name: String) -> void: segments.append(i)
	EventBus.track_segment_entered.connect(seg_cb)
	# Typing segments pause the wave director, so the sector runs that much longer.
	var typing_extra := 0.0
	for segment in world.stage.typing_segments:
		if segment != null and segment.trigger == TypingSegmentDef.Trigger.TIME:
			typing_extra += segment.duration + 3.0
	_steps(world, int((world.stage.duration + typing_extra) * 60.0) + 60 * 12)
	EventBus.boss_spawned.disconnect(cb)
	EventBus.track_segment_entered.disconnect(seg_cb)
	assert_gte(spawned_at[0], t.start_of(t.arena_index()) - 1.0, "the boss arrives in the arena")
	assert_true(world.track.locked)
	assert_eq(segments, [0, 1, 2, 3, 4, 5, 6, 7], "every segment played in order")


func test_player_dies_touching_the_floor() -> void:
	var t: LevelTrackDef = load(TRACK_PATH)
	var world := _world(t)
	world.track.distance = t.start_of(3)
	world.controller.health.invulnerable_time = 0.0
	var floor_y := world.track.terrain_at(world.player.position.x).y
	world.player.position.y = floor_y + 4.0
	var lives := world.lives
	world._resolve_player_hits()
	assert_eq(world.lives, lives - 1)
	assert_false(world.controller.alive)


func test_player_shots_stop_on_terrain() -> void:
	var t: LevelTrackDef = load(TRACK_PATH)
	var world := _world(t)
	world.track.distance = t.start_of(3)
	var floor_y := world.track.terrain_at(600.0).y
	world.bullets.spawn(SHOT, Vector2(600, floor_y + 30.0), Vector2(900, 0), BulletField.Team.PLAYER)
	world.bullets.spawn(SHOT, Vector2(600, 360), Vector2(900, 0), BulletField.Team.PLAYER)
	world.step(GameWorld.DT)
	assert_eq(world.bullets.overlapping(BulletField.Team.PLAYER, Vector2(615, floor_y + 30.0), 24.0).size(), 0,
		"the shot inside the floor is stopped")
	assert_eq(world.bullets.overlapping(BulletField.Team.PLAYER, Vector2(615, 360), 24.0).size(), 1,
		"the shot in open air flies on")


func test_set_pieces_spawn_their_enemies() -> void:
	var t: LevelTrackDef = load(TRACK_PATH)
	var world := _world(t)
	var seg := 3
	var piece: SetPieceDef = null
	for p in t.segments[seg].set_pieces:
		if p.enemy != null:
			piece = p
	assert_not_null(piece, "segment 4 has a set piece with an enemy")
	world.track.distance = t.start_of(seg) + piece.at.x - TrackRuntime.TRIGGER_X - 1.0
	world.track.current = seg
	var before := world.ctx.enemies.size()
	_steps(world, 2)
	var found := false
	for e in world.ctx.enemies.slice(before):
		if e.def == piece.enemy:
			found = true
	assert_true(found)


func test_segment_music_cue_plays_on_entry() -> void:
	var md := MusicDirector.new()
	add_child_autofree(md)
	var level: LevelDef = LevelLibrary.by_id(&"level_1").duplicate()
	var t: LevelTrackDef = (load(TRACK_PATH) as LevelTrackDef).duplicate()
	var seg: SegmentDef = t.segments[2].duplicate()
	seg.music = load("res://data/music/stage_hardsurface_pixel.tres")
	t.segments = t.segments.duplicate()
	t.segments[2] = seg
	level.track = t
	LevelLibrary.activate(level)
	assert_eq(md.segment_music(2), seg.music)
	assert_null(md.segment_music(1), "segments without a cue keep the music")
	EventBus.track_segment_entered.emit(2, seg.id, seg.display_name)
	assert_eq(md.current, seg.music)


func test_sector_without_a_track_runs_on_the_plain_timeline() -> void:
	var world := _world(null)
	assert_null(world.track)
	assert_null(world.ctx.track)
	assert_eq(world.ctx.terrain_height_at(200.0), TerrainStrip.NONE)
	assert_almost_eq(world.stage.duration, RunSim.STAGE.duration, 0.001, "the stage is played as authored")
	assert_false(world.backdrop.is_tracked())
	_steps(world, 30)
	assert_eq(world.ctx.scroll_speed, RunSim.STAGE.scroll_speed)
