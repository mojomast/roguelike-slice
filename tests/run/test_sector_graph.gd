extends GutTest
## MAP-1 contract tests: the seeded branching sector graph generator. Pure,
## deterministic data: layered rows, born/terminal edge rules, one boss at the
## end, every path reaching it, and a lossless dictionary round-trip.

const SEED_COUNT := 60


func test_graph_is_connected_and_layered() -> void:
	var graph := SectorGraph.generate(7)
	assert_eq(graph.layers, SectorGraph.DEFAULT_LAYERS, "the default layer count is used")
	assert_eq(graph.width, SectorGraph.DEFAULT_WIDTH, "the default width is used")
	var nodes := graph.nodes()
	assert_gt(nodes.size(), 0, "the graph has nodes")

	var by_layer := {}
	var by_id := {}
	var incoming := {}
	var bosses := 0
	for node_any in nodes:
		var node: Dictionary = node_any
		var id: StringName = node["id"]
		var layer := int(node["layer"])
		var lane := int(node["lane"])
		var kind: StringName = node["kind"]
		assert_true(SectorGraph.KINDS.has(kind), "kind %s is declared" % kind)
		assert_between(layer, 0, graph.layers - 1, "node %s layer is in range" % id)
		assert_between(lane, 0, graph.width - 1, "node %s lane is in range" % id)
		assert_false(by_id.has(id), "node id %s is unique" % id)
		by_id[id] = node
		if not by_layer.has(layer):
			by_layer[layer] = []
		var layer_list: Array = by_layer[layer]
		layer_list.append(node)
		if kind == SectorGraph.BOSS:
			bosses += 1
	assert_eq(bosses, 1, "exactly one boss is generated")
	var boss_layer: Array = by_layer[graph.layers - 1]
	assert_eq(boss_layer.size(), 1, "the boss is alone on the last layer")
	for layer in graph.layers - 1:
		var row: Array = by_layer[layer]
		assert_eq(row.size(), graph.width, "layer %d is a full row of lanes" % layer)

	for node_any in nodes:
		var node: Dictionary = node_any
		for dst in graph.edges_from(node["id"]):
			incoming[dst] = int(incoming.get(dst, 0)) + 1

	for node_any in nodes:
		var node: Dictionary = node_any
		var id: StringName = node["id"]
		var layer := int(node["layer"])
		var lane := int(node["lane"])
		var outs := graph.edges_from(id)
		if layer < graph.layers - 1:
			assert_gt(outs.size(), 0, "node %s has an outgoing edge" % id)
		else:
			assert_eq(outs.size(), 0, "the boss has no outgoing edge")
		if layer > 0:
			assert_gt(int(incoming.get(id, 0)), 0, "node %s has an incoming edge" % id)
		else:
			assert_eq(int(incoming.get(id, 0)), 0, "the first layer has no incoming edge")
		for dst in outs:
			var target: Dictionary = by_id[dst]
			assert_eq(int(target["layer"]), layer + 1, "edges only join adjacent layers")
			var next_row: Array = by_layer[layer + 1]
			if next_row.size() > 1:
				assert_true(absi(int(target["lane"]) - lane) <= SectorGraph.MAX_LANE_SPAN,
					"edge %s -> %s respects the lane-distance limit" % [id, dst])

	assert_true(_all_reachable_from_start(graph), "every node is reachable from the first layer")
	assert_true(_all_reach_boss(graph), "every node can reach the boss")
	assert_false(_has_crossing(graph), "no route edge crosses another")


func test_same_seed_same_graph() -> void:
	var a := SectorGraph.generate(1234)
	var b := SectorGraph.generate(1234)
	assert_eq(a.to_dict(), b.to_dict(), "the same seed builds the same graph")
	assert_eq(a.paths(), b.paths(), "the same seed lists the same paths")
	var c := SectorGraph.generate(4321)
	assert_ne(a.to_dict(), c.to_dict(), "a different seed rolls a different graph")


func test_every_path_reaches_boss() -> void:
	for seed in range(1, 11):
		var graph := SectorGraph.generate(seed)
		var paths := graph.paths()
		assert_gt(paths.size(), 0, "seed %d generates paths" % seed)
		var start_ids := {}
		for node in graph.nodes():
			if int(node["layer"]) == 0:
				start_ids[node["id"]] = true
		var covered := {}
		var seen := {}
		for path_any in paths:
			var path: Array = path_any
			assert_eq(path.size(), graph.layers,
				"seed %d path spans every layer" % seed)
			var first: StringName = path[0]
			var last: StringName = path[path.size() - 1]
			assert_eq(int(_node(graph, first)["layer"]), 0, "a path starts on the first layer")
			var last_node := _node(graph, last)
			assert_eq(int(last_node["layer"]), graph.layers - 1, "a path ends on the last layer")
			assert_eq(last_node["kind"], SectorGraph.BOSS, "a path ends on the boss")
			covered[first] = true
			var key := _path_key(path)
			assert_false(seen.has(key), "path %s is listed once" % key)
			seen[key] = true
			for i in range(1, path.size()):
				var prev: StringName = path[i - 1]
				var nxt: StringName = path[i]
				assert_true(graph.edges_from(prev).has(nxt),
					"path follows the real edge %s -> %s" % [prev, nxt])
				assert_eq(int(_node(graph, nxt)["layer"]),
					int(_node(graph, prev)["layer"]) + 1, "path layers advance by one")
		assert_eq(covered.size(), start_ids.size(),
			"seed %d gives every starting node a full path" % seed)


func test_no_elite_before_min_layer() -> void:
	for seed in range(1, SEED_COUNT + 1):
		var graph := SectorGraph.generate(seed)
		var middle := graph.layers / 2
		var middle_guaranteed := false
		for node_any in graph.nodes():
			var node: Dictionary = node_any
			var layer := int(node["layer"])
			var kind: StringName = node["kind"]
			if kind == SectorGraph.ELITE:
				assert_gte(layer, SectorGraph.MIN_ELITE_LAYER,
					"seed %d places no elite before layer %d" % [seed, SectorGraph.MIN_ELITE_LAYER])
			if layer == middle and SectorGraph.MIDDLE_GUARANTEE.has(kind):
				middle_guaranteed = true
		assert_true(middle_guaranteed,
			"seed %d guarantees a %s on the middle layer" % [seed, SectorGraph.MIDDLE_GUARANTEE])
		var last_layer := _layer_nodes(graph, graph.layers - 1)
		assert_eq(last_layer.size(), 1, "seed %d keeps the last layer to one node" % seed)
		assert_eq(last_layer[0]["kind"], SectorGraph.BOSS, "the last node is the boss")


func test_round_trip() -> void:
	var original := SectorGraph.generate(424242)
	var data := original.to_dict()
	var restored := SectorGraph.from_dict(data)
	assert_eq(restored.to_dict(), data, "to_dict/from_dict round-trips losslessly")
	assert_eq(restored.paths(), original.paths(), "the restored graph keeps every path")
	for node_any in original.nodes():
		var node: Dictionary = node_any
		var id: StringName = node["id"]
		assert_eq(restored.edges_from(id), original.edges_from(id),
			"the restored graph keeps the edges of %s" % id)
	var parsed: Variant = JSON.parse_string(JSON.stringify(data))
	assert_true(parsed is Dictionary, "the graph dictionary survives JSON")
	var parsed_dict: Dictionary = parsed
	var json_graph := SectorGraph.from_dict(parsed_dict)
	assert_eq(json_graph.to_dict(), data, "the JSON form rebuilds the same graph")


func _node(graph: SectorGraph, id: StringName) -> Dictionary:
	for node_any in graph.nodes():
		var node: Dictionary = node_any
		if node["id"] == id:
			return node
	return {}


func _layer_nodes(graph: SectorGraph, layer: int) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for node_any in graph.nodes():
		var node: Dictionary = node_any
		if int(node["layer"]) == layer:
			out.append(node)
	return out


func _path_key(path: Array) -> String:
	var parts := PackedStringArray()
	for id in path:
		parts.append(String(id))
	return "/".join(parts)


func _all_reachable_from_start(graph: SectorGraph) -> bool:
	var visited := {}
	var queue: Array[StringName] = []
	for node_any in graph.nodes():
		var node: Dictionary = node_any
		if int(node["layer"]) == 0:
			var id: StringName = node["id"]
			visited[id] = true
			queue.append(id)
	while not queue.is_empty():
		var id: StringName = queue.pop_front()
		for dst in graph.edges_from(id):
			if visited.has(dst):
				continue
			visited[dst] = true
			queue.append(dst)
	return visited.size() == graph.nodes().size()


func _all_reach_boss(graph: SectorGraph) -> bool:
	var parents := {}
	for node_any in graph.nodes():
		var node: Dictionary = node_any
		var id: StringName = node["id"]
		for dst in graph.edges_from(id):
			if not parents.has(dst):
				parents[dst] = []
			var sources: Array = parents[dst]
			sources.append(id)
	var boss_id: StringName = &""
	for node_any in graph.nodes():
		var node: Dictionary = node_any
		if node["kind"] == SectorGraph.BOSS:
			boss_id = node["id"]
	if boss_id == &"":
		return false
	var visited := {boss_id: true}
	var queue: Array[StringName] = [boss_id]
	while not queue.is_empty():
		var id: StringName = queue.pop_front()
		var incoming: Array = parents.get(id, [])
		for src_any in incoming:
			var src: StringName = src_any
			if visited.has(src):
				continue
			visited[src] = true
			queue.append(src)
	return visited.size() == graph.nodes().size()


func _has_crossing(graph: SectorGraph) -> bool:
	var by_id := {}
	for node_any in graph.nodes():
		var node: Dictionary = node_any
		by_id[node["id"]] = node
	for layer in graph.layers - 1:
		var spans: Array = []
		for node_any in graph.nodes():
			var node: Dictionary = node_any
			if int(node["layer"]) != layer:
				continue
			for dst in graph.edges_from(node["id"]):
				var target: Dictionary = by_id[dst]
				spans.append([int(node["lane"]), int(target["lane"])])
		for i in spans.size():
			for j in range(i + 1, spans.size()):
				var a: Array = spans[i]
				var b: Array = spans[j]
				if int(a[0]) < int(b[0]) and int(a[1]) > int(b[1]):
					return true
	return false
