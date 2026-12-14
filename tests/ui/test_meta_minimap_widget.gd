extends GutTest
## TST-COVER-C: MetaMinimap is the thin Control that draws a MinimapModel.
## The draw pass must stay safe headless for a small graph and a null model.

class _DrawProbe extends MetaMinimap:
	var draws := 0

	func _draw() -> void:
		draws += 1
		super._draw()


func _model() -> MinimapModel:
	var model := MinimapModel.new()
	model.configure(Rect2(0, 0, 1000, 500), Vector2i(4, 3))
	model.set_markers([
		{"id": "boss", "pos": Vector2(900, 100), "kind": "boss"},
		{"id": "elite", "pos": Vector2(750, 250), "kind": "elite"},
		{"id": "pickup", "pos": Vector2(100, 400), "kind": "pickup"},
		{"id": "enemy", "pos": Vector2(500, 250), "kind": "enemy"},
	])
	model.reveal(Vector2(500, 250), 160.0)
	return model


func test_draws_without_error_for_a_small_graph() -> void:
	var minimap := _DrawProbe.new()
	minimap.model = _model()
	minimap.player_pos = Vector2(500, 250)
	add_child_autofree(minimap)
	minimap.active = true
	minimap.queue_redraw()
	await wait_process_frames(2)

	assert_true(is_instance_valid(minimap))
	assert_gt(minimap.draws, 0, "the draw path ran on a configured small model")
	assert_eq(minimap.model.map_size(), Vector2i(4, 3))
	assert_eq(minimap.size, MetaMinimap.VIEW_SIZE)

	minimap.model = null
	minimap.queue_redraw()
	await wait_process_frames(1)
	assert_true(is_instance_valid(minimap), "a null model is a no-op, not an error")

	minimap.free()
	assert_false(is_instance_valid(minimap), "the widget frees cleanly")
