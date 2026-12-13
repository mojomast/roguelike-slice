class_name SectorGraph
extends RefCounted
## Seeded Slay-the-Spire-style branching sector map, as pure data. Separate from
## the SectorMap UI in src/ui/sector_map.gd (which draws a run's three-sector
## route); this generator produces the full run-length graph that a later wiring
## ticket consumes. Generation is deterministic: all randomness comes from a
## SeededRng derived from the caller's seed, and every rule below is data first.

const DEFAULT_LAYERS := 6
const DEFAULT_WIDTH := 4
const MIN_LAYERS := 2
const MAX_LAYERS := 16
const MIN_WIDTH := 2
const MAX_WIDTH := 8

const COMBAT: StringName = &"combat"
const ELITE: StringName = &"elite"
const SHOP: StringName = &"shop"
const REST: StringName = &"rest"
const EVENT: StringName = &"event"
const BOSS: StringName = &"boss"

const KINDS: Array[StringName] = [COMBAT, ELITE, SHOP, REST, EVENT, BOSS]

## Relative weights for non-boss nodes. BOSS is never rolled: the last layer is
## built as a single boss node.
const KIND_WEIGHTS: Dictionary = {
	COMBAT: 52.0,
	ELITE: 10.0,
	SHOP: 10.0,
	REST: 13.0,
	EVENT: 15.0,
}

## Per-layer rules. Elites may not appear before this layer index, and the
## middle layer always offers at least one of the guaranteed kinds.
const MIN_ELITE_LAYER := 2
const MIDDLE_GUARANTEE: Array[StringName] = [SHOP, REST]

## Edges may tilt at most this many lanes. Identity edges are always present so
## every row stays connected; the tilt is the only branching.
const MAX_LANE_SPAN := 1
const DIAGONAL_CHANCE := 0.55
const SEED_SALT := "sector_graph"

var seed_value: int = 0
var layers: int = 0
var width: int = 0

var _nodes: Array[Dictionary] = []
var _by_id: Dictionary = {}
var _edges: Dictionary = {}


## Builds a fresh graph. Callers pass the run seed; nothing reads the global
## RNG or the clock.
static func generate(p_seed: int, p_layers: int = DEFAULT_LAYERS,
		p_width: int = DEFAULT_WIDTH) -> SectorGraph:
	var graph := SectorGraph.new()
	graph._build(p_seed, clampi(p_layers, MIN_LAYERS, MAX_LAYERS),
		clampi(p_width, MIN_WIDTH, MAX_WIDTH))
	return graph


## Every node as a plain dictionary: {id, layer, lane, kind}. The returned
## dictionaries are copies so callers cannot mutate the graph through them.
func nodes() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for node in _nodes:
		out.append(node.duplicate())
	return out


## Outgoing edges of one node, ordered by destination lane. The returned array
## is a copy.
func edges_from(id: StringName) -> Array[StringName]:
	var out: Array[StringName] = []
	var targets: Array = _edges.get(id, [])
	for dst in targets:
		out.append(StringName(dst))
	return out


## Every complete start-to-boss path, each as an array of node ids. Paths are
## sorted by id sequence so two equal graphs list them identically.
func paths() -> Array[Array]:
	var out: Array[Array] = []
	for src in _layer_nodes(0):
		var start_id: StringName = src["id"]
		var path: Array[StringName] = []
		_walk(start_id, path, out)
	out.sort_custom(func(a: Array, b: Array) -> bool: return _path_key(a) < _path_key(b))
	return out


## Plain-dictionary form (JSON-safe: ids and kinds become strings). Round-trips
## through from_dict().
func to_dict() -> Dictionary:
	var node_list: Array[Dictionary] = []
	for node in _nodes:
		node_list.append({
			"id": String(node["id"]),
			"layer": int(node["layer"]),
			"lane": int(node["lane"]),
			"kind": String(node["kind"]),
		})
	var edge_map := {}
	for src_any in _edges.keys():
		var src: StringName = src_any
		var targets_in: Array = _edges[src]
		var targets_out: Array[String] = []
		for dst_any in targets_in:
			targets_out.append(String(dst_any))
		edge_map[String(src)] = targets_out
	return {
		"seed": seed_value,
		"layers": layers,
		"width": width,
		"nodes": node_list,
		"edges": edge_map,
	}


## Rebuilds a graph from to_dict() output (also accepts JSON-parsed data).
static func from_dict(data: Dictionary) -> SectorGraph:
	var graph := SectorGraph.new()
	graph.seed_value = int(data.get("seed", 0))
	graph.layers = int(data.get("layers", 0))
	graph.width = int(data.get("width", 0))
	var raw_nodes: Array = data.get("nodes", [])
	for raw_any in raw_nodes:
		var raw: Dictionary = raw_any
		var id := StringName(String(raw.get("id", "")))
		var node := {
			"id": id,
			"layer": int(raw.get("layer", 0)),
			"lane": int(raw.get("lane", 0)),
			"kind": StringName(String(raw.get("kind", String(COMBAT)))),
		}
		graph._nodes.append(node)
		graph._by_id[id] = node
	var raw_edges: Dictionary = data.get("edges", {})
	for key_any in raw_edges.keys():
		var src := StringName(String(key_any))
		var targets: Array[StringName] = []
		var raw_targets: Array = raw_edges[key_any]
		for dst_any in raw_targets:
			targets.append(StringName(String(dst_any)))
		graph._edges[src] = targets
	return graph


func _build(p_seed: int, p_layers: int, p_width: int) -> void:
	seed_value = p_seed
	layers = p_layers
	width = p_width
	_nodes.clear()
	_by_id.clear()
	_edges.clear()
	var rng := SeededRng.new(SeededRng.derive(seed_value, SEED_SALT))
	for layer in layers:
		var lane_count := width if layer < layers - 1 else 1
		for lane in lane_count:
			var kind: StringName = BOSS if layer == layers - 1 else _roll_kind(layer, rng)
			var id := StringName("L%d_%d" % [layer, lane])
			var node := {"id": id, "layer": layer, "lane": lane, "kind": kind}
			_nodes.append(node)
			_by_id[id] = node
	_force_middle_rule(rng)
	_connect_layers(rng)


static func _roll_kind(layer: int, rng: SeededRng) -> StringName:
	var pool: Array = []
	var weights: Array[float] = []
	for kind_any in KINDS:
		var kind: StringName = kind_any
		if kind == BOSS:
			continue
		if kind == ELITE and layer < MIN_ELITE_LAYER:
			continue
		pool.append(kind)
		weights.append(float(KIND_WEIGHTS[kind]))
	var picked: Variant = rng.weighted_pick(pool, weights)
	if picked == null:
		return COMBAT
	return StringName(picked)


func _force_middle_rule(rng: SeededRng) -> void:
	var middle := layers / 2
	if middle <= 0 or middle >= layers - 1:
		return
	var lane := rng.randi_range(0, width - 1)
	var kind: StringName = MIDDLE_GUARANTEE[rng.randi_range(0, MIDDLE_GUARANTEE.size() - 1)]
	for node in _nodes:
		if int(node["layer"]) == middle and int(node["lane"]) == lane:
			node["kind"] = kind
			return


## Builds crossing-free edges: identity first, then an optional +1 tilt. Because
## a source only ever targets its own lane and the one to the right, earlier
## lanes can never point past a later lane, so routes cannot cross.
func _connect_layers(rng: SeededRng) -> void:
	for layer in layers - 1:
		var src_nodes := _layer_nodes(layer)
		var dst_nodes := _layer_nodes(layer + 1)
		var single_target := dst_nodes.size() == 1
		for src_any in src_nodes:
			var src: Dictionary = src_any
			var src_id: StringName = src["id"]
			var src_lane := int(src["lane"])
			var targets: Array[StringName] = []
			for dst_any in dst_nodes:
				var dst: Dictionary = dst_any
				var dst_id: StringName = dst["id"]
				var dst_lane := int(dst["lane"])
				if single_target:
					targets.append(dst_id)
					continue
				var span := dst_lane - src_lane
				if span == 0:
					targets.append(dst_id)
				elif span > 0 and span <= MAX_LANE_SPAN and rng.chance(DIAGONAL_CHANCE):
					targets.append(dst_id)
			_edges[src_id] = targets


func _layer_nodes(layer: int) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for node in _nodes:
		if int(node["layer"]) == layer:
			out.append(node)
	return out


func _walk(id: StringName, path: Array[StringName], out: Array[Array]) -> void:
	path.append(id)
	var next := edges_from(id)
	if next.is_empty():
		out.append(path.duplicate())
	else:
		for dst in next:
			_walk(dst, path, out)
	path.pop_back()


static func _path_key(path: Array) -> String:
	var parts := PackedStringArray()
	for id in path:
		parts.append(String(id))
	return "/".join(parts)
