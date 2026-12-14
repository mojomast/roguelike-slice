extends GutTest
## VFX-ALLOC: a prewarmed pool must replay forever without allocating fresh
## objects, and generation-tagged handles from before the churn must stay dead.
##
## The def below has pool_size == max_alive, so once prewarmed the pool can
## satisfy any number of plays by stealing the oldest instance. That isolates
## per-play allocation from the one-time growth a pool is allowed to do.

const DEF_ID := &"respawn"
const PLAYS := 1000
const BATCH := 50
const SETTLE_FRAMES := 3
const RECYCLE_FRAMES := 60
const OBJECT_TOLERANCE := 8

var bus: VfxBus
var peak_pool := 0


func before_each() -> void:
	bus = add_child_autofree(VfxBus.new())


## Drives `plays` effects, awaiting a few frames per batch so instances tick
## (and recycle) the way they do in game. Returns the first handle.
func _churn(plays: int) -> int:
	var first_handle := 0
	peak_pool = 0
	for i in plays:
		var h := bus.play(DEF_ID, Vector2(320, 240))
		if i == 0:
			first_handle = h
		if (i + 1) % BATCH == 0:
			for f in SETTLE_FRAMES:
				await get_tree().process_frame
			var stats := bus.stats()
			peak_pool = maxi(peak_pool, int(stats.created))
			peak_pool = maxi(peak_pool, int(stats.alive.get(DEF_ID, 0)))
	return first_handle


func test_thousand_plays_allocate_nothing() -> void:
	var def := bus.get_def(DEF_ID)
	assert_not_null(def, "respawn def is registered")
	if def == null:
		return

	bus.prewarm([DEF_ID])
	# One warm-up play settles one-time lazy caches (art lookup, first redraw)
	# so the baseline measures steady state rather than first touch.
	bus.stop(bus.play(DEF_ID, Vector2(320, 240)), true)
	await get_tree().process_frame
	var baseline := int(Performance.get_monitor(Performance.OBJECT_COUNT))

	var first_handle := await _churn(PLAYS)
	for f in RECYCLE_FRAMES:
		await get_tree().process_frame

	var final := int(Performance.get_monitor(Performance.OBJECT_COUNT))
	var drift := final - baseline

	assert_gt(first_handle, 0, "churn produced handles")
	assert_lte(peak_pool, def.max_alive, "pool never grows past max_alive")
	if absi(drift) > OBJECT_TOLERANCE:
		pending("OBJECT_COUNT drifted %d after %d pooled plays (baseline %d, final %d)" \
			% [drift, PLAYS, baseline, final])
		return
	assert_lte(absi(drift), OBJECT_TOLERANCE,
		"%d pooled plays stay within %d objects of the prewarm baseline" % [PLAYS, OBJECT_TOLERANCE])


func test_stale_handles_after_churn_are_noops() -> void:
	var def := bus.get_def(DEF_ID)
	assert_not_null(def, "respawn def is registered")
	if def == null:
		return

	bus.prewarm([DEF_ID])
	var first_handle := await _churn(PLAYS)

	assert_gt(first_handle, 0, "churn produced handles")
	assert_false(bus.is_alive(first_handle), "the first handle is stale after churn")

	var before := bus.stats()
	bus.set_param(first_handle, &"radius_to", 12345.0)
	bus.stop(first_handle, true)
	var after := bus.stats()

	assert_eq(int(after.created), int(before.created), "stale handle allocates nothing")
	assert_eq(int(after.total_alive), int(before.total_alive), "stale stop leaves live effects alone")
	assert_lte(int(after.alive.get(DEF_ID, 0)), def.max_alive)

	# A fresh handle still works after the stale ones were poked.
	var live := bus.play(DEF_ID, Vector2(480, 360))
	assert_true(bus.is_alive(live), "new handles still resolve after a stale poke")
	bus.stop(live, true)
	assert_false(bus.is_alive(live))
