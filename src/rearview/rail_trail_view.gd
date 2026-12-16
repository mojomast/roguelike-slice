class_name RailTrailView
extends RefCounted
## Recorded paths, including detached tails after impact. These cosmetic
## records are bounded independently of the gameplay missile pool.

const CAP := 128
const POINTS := 24
var live: Array[Dictionary] = []
var _idle: Array[Dictionary] = []
var _by_id: Dictionary = {}


func _init() -> void:
	for i in CAP:
		var points := PackedVector3Array()
		points.resize(POINTS)
		_idle.append({"points": points, "id": 0, "count": 0, "head": 0,
			"seen": 0.0, "sampled": -1.0, "life": 0.7, "params": {}})


func sample(primitives: Array[Dictionary], clock: float) -> void:
	for i in range(live.size() - 1, -1, -1):
		var trail := live[i]
		if clock - float(trail.seen) >= float(trail.life):
			_by_id.erase(trail.id)
			live.remove_at(i)
			_idle.append(trail)
	for p in primitives:
		if p.kind != &"missile" or float(p.delay) > 0.0:
			continue
		var id := int(p.serial)
		if not _by_id.has(id):
			if _idle.is_empty():
				continue
			var metadata: Dictionary = p.get("trail", {})
			var params: Dictionary = {}
			for block: Dictionary in metadata.get("blocks", []):
				if block.block == &"line_trail":
					params = block.params
			if params.is_empty():
				continue
			var trail: Dictionary = _idle.pop_back()
			trail.id = id
			trail.count = 0
			trail.head = 0
			trail.sampled = -1.0
			trail.life = maxf(0.05, float(metadata.get("life", 0.7)))
			trail.params = params
			_by_id[id] = trail
			live.append(trail)
		var trail: Dictionary = _by_id[id]
		trail.seen = clock
		if trail.sampled == clock:
			continue
		trail.points[trail.head] = p.position
		trail.head = (int(trail.head) + 1) % POINTS
		trail.count = mini(int(trail.count) + 1, mini(POINTS, int(trail.params.get("points", POINTS))))
		trail.sampled = clock


func draw(view: Node2D, projector: DepthProjector, clock: float) -> void:
	for trail in live:
		var params: Dictionary = trail.params
		var colors: Array = params.get("colors", [Color.WHITE, Color.TRANSPARENT])
		var fade := clampf(1.0 - (clock - float(trail.seen)) / float(trail.life), 0.0, 1.0)
		for i in range(1, int(trail.count)):
			var index := posmod(int(trail.head) - int(trail.count) + i, POINTS)
			var at: Vector3 = trail.points[index]
			var before: Vector3 = trail.points[posmod(index - 1, POINTS)]
			if minf(at.z, before.z) <= 0.3:
				continue
			var start: Vector2 = projector.project(before).screen
			var end: Vector2 = projector.project(at).screen
			var t := float(i) / maxf(1, int(trail.count) - 1)
			var color: Color = (colors[-1] as Color).lerp(colors[0], t)
			color.a *= fade
			var width := projector.projected_radius(float(params.get("width", 10)) * RailWeaponSpace.UNITS, at.z)
			view.draw_line(start, end, color, clampf(width, 1, 24), true)
			if i >= int(trail.count) - int(params.get("core_points", 6)):
				var hot: Color = params.get("core_color", Color.WHITE)
				hot.a *= fade * t
				var core := projector.projected_radius(float(params.get("core_width", 3.5)) * RailWeaponSpace.UNITS, at.z)
				view.draw_line(start, end, hot, clampf(core, 1, 8), true)
