extends GutTest
## STAGE-SELECT: wrapping region order, finale last, region 1 unchanged.


const MAIN := preload("res://src/core/main.tscn")

const ORDER := {
	1: ["level_1", "level_2", "level_3", "level_4", "level_5"],
	2: ["level_2", "level_3", "level_4", "level_1", "level_5"],
	3: ["level_3", "level_4", "level_1", "level_2", "level_5"],
	4: ["level_4", "level_1", "level_2", "level_3", "level_5"],
}


func after_each() -> void:
	StageCampaign.disarm()
	get_tree().paused = false


func test_order_for_each_start_wraps_then_finale() -> void:
	for start in ORDER.keys():
		var ids := _strings(StageCampaign.order_for(int(start)))
		assert_eq(ids, ORDER[start], "start %s" % str(start))
		assert_eq(ids[ids.size() - 1], "level_5", "finale is last")
		var early: Array = ids.slice(0, 4)
		early.sort()
		assert_eq(early, ["level_1", "level_2", "level_3", "level_4"], "four regions before the finale")
		assert_false(early.has("level_5"), "stage 5 is not reachable early")


func test_run_walks_that_order_for_each_start() -> void:
	for start in [1, 2, 3, 4]:
		var played := _played(int(start))
		assert_eq(played, ORDER[start], "start %d walked the campaign" % start)
		assert_eq(played.size(), RunState.TOTAL_SECTORS)
		assert_eq(played[played.size() - 1], "level_5")


func test_stage_five_cannot_be_a_start() -> void:
	assert_eq(StageCampaign.clamp_start(5), 1)
	assert_eq(StageCampaign.clamp_start(0), 1)
	var run := RunState.new(3, &"", RunState.DEFAULT_DECK_ID, 5)
	assert_eq(run.campaign_start, 1)
	assert_eq(String(run.current_level_id()), "level_1")


func test_region_one_map_matches_a_normal_run() -> void:
	for seed in [1, 7, 42, 99]:
		var plain := RunState.new(seed)
		var armed := RunState.new(seed, &"", RunState.DEFAULT_DECK_ID, 1)
		assert_eq(armed.campaign_start, 1)
		assert_eq(armed.map_signature(), plain.map_signature(), "seed %d" % seed)


func test_later_start_keeps_the_route_graph() -> void:
	var plain := RunState.new(11)
	var mid := RunState.new(11, &"", RunState.DEFAULT_DECK_ID, 3)
	assert_eq(_shape(mid), _shape(plain), "only level ids change")
	assert_eq(String(mid.current_level_id()), "level_3")
	assert_ne(String(mid.current_level_id()), String(plain.current_level_id()))
	for col_any in mid.sector_map:
		var col: Array = col_any
		var first := String((col[0] as RunState.RouteNode).level_id)
		for node_any in col:
			var node := node_any as RunState.RouteNode
			assert_eq(String(node.level_id), first, "a column plays one region")


func test_snapshot_round_trip_keeps_a_later_start() -> void:
	var run := RunState.new(4, &"", RunState.DEFAULT_DECK_ID, 3)
	var snapshot := RunSnapshot.capture(run)
	assert_eq(int(snapshot["campaign_start"]), 3)
	var restored := RunSnapshot.restore(snapshot)
	assert_not_null(restored, str(RunSnapshot.last_errors))
	assert_eq(restored.campaign_start, 3)
	assert_eq(restored.map_signature(), run.map_signature())
	snapshot.erase("campaign_start")
	var legacy := RunSnapshot.restore(snapshot)
	assert_not_null(legacy, str(RunSnapshot.last_errors))
	assert_eq(legacy.campaign_start, 1, "old snapshots stay a region-1 run")


func test_ranked_only_on_a_full_clear_for_a_later_start() -> void:
	assert_true(StageCampaign.score_is_ranked(1, false, DifficultyLevel.Id.NORMAL, false),
		"a region-1 loss still posts, same as today")
	assert_true(StageCampaign.score_is_ranked(1, true, DifficultyLevel.Id.HARD, false))
	assert_false(StageCampaign.score_is_ranked(1, true, DifficultyLevel.Id.EASY, false))
	assert_false(StageCampaign.score_is_ranked(1, true, DifficultyLevel.Id.NORMAL, true))
	assert_false(StageCampaign.score_is_ranked(2, false, DifficultyLevel.Id.NORMAL, false),
		"dying before the finale is unranked")
	assert_false(StageCampaign.score_is_ranked(4, false, DifficultyLevel.Id.HARD, false))
	assert_true(StageCampaign.score_is_ranked(3, true, DifficultyLevel.Id.NORMAL, false),
		"clearing all five from region 3 is ranked")
	assert_true(StageCampaign.score_is_ranked(4, true, DifficultyLevel.Id.HARD, false))
	assert_false(StageCampaign.score_is_ranked(2, true, DifficultyLevel.Id.STORY, false))
	assert_false(StageCampaign.score_is_ranked(3, true, DifficultyLevel.Id.NORMAL, true))


func test_controller_starts_where_the_title_armed() -> void:
	StageCampaign.arm(4)
	var main: Node = add_child_autofree(MAIN.instantiate())
	var rc := main.get_node("RunController") as RunController
	EventBus.start_requested.emit(15)
	assert_eq(rc.run.campaign_start, 4)
	assert_eq(String(rc.run.current_level_id()), "level_4")
	assert_eq(rc.level.id, &"level_4")


func test_controller_without_an_arm_starts_at_region_one() -> void:
	StageCampaign.disarm()
	var main: Node = add_child_autofree(MAIN.instantiate())
	var rc := main.get_node("RunController") as RunController
	EventBus.start_requested.emit(15)
	assert_eq(rc.run.campaign_start, 1)
	assert_eq(rc.level.id, &"level_1")


func _played(start: int) -> Array:
	var run := RunState.new(21, &"", RunState.DEFAULT_DECK_ID, start)
	var ids: Array = []
	for _i in RunState.TOTAL_SECTORS:
		ids.append(String(run.current_level_id()))
		if run.is_final_sector():
			break
		var offer := run.offered_routes()
		assert_gt(offer.size(), 0, "a route is offered before the finale")
		assert_not_null(run.choose_route(offer[0].id))
		run.advance()
	return ids


func _strings(ids: Array[StringName]) -> Array:
	var out: Array = []
	for id in ids:
		out.append(String(id))
	return out


func _shape(run: RunState) -> Array:
	var out: Array = []
	for col_any in run.sector_map:
		var col: Array = col_any
		for node_any in col:
			var node := node_any as RunState.RouteNode
			var edges := PackedStringArray()
			for nid in node.next_ids:
				edges.append(String(nid))
			out.append("%s:%s->%s" % [String(node.id), String(node.kind), ",".join(edges)])
	return out
