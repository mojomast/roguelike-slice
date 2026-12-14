class_name BossPartBars
extends Node2D
## In-world health bars over the destructible parts of a boss, so a 2-3x hull
## still shows which weak point is hurt and how close it is to breaking. Purely
## cosmetic: reads part health, never writes gameplay state. A part's bar shows
## only once it is damaged, and is gone when the part is destroyed.

const BAR_SIZE := Vector2(54.0, 6.0)
const BAR_GAP := 10.0
const BACK := Color(0.0, 0.0, 0.0, 0.7)

var _parts: Array[BossPart] = []
var _scale := 1.0


func setup(parts: Array[BossPart], body_scale: float) -> void:
	_parts = parts
	_scale = body_scale
	z_index = 5


## 0..1 fill for a part's bar; -1 when no bar should draw (full health, dead).
static func fill_for(part: BossPart) -> float:
	if part == null or not is_instance_valid(part) or part.dead:
		return -1.0
	var f := part.health_fraction()
	return f if f < 0.999 else -1.0


func _process(_delta: float) -> void:
	queue_redraw()


func _draw() -> void:
	for part in _parts:
		var f := fill_for(part)
		if f < 0.0:
			continue
		var radius := part.part_def.hitbox_radius * _scale
		var size := BAR_SIZE * clampf(_scale, 1.0, 2.0)
		var top_left := part.position + Vector2(-size.x * 0.5, -radius - BAR_GAP - size.y)
		draw_rect(Rect2(top_left - Vector2.ONE, size + Vector2(2, 2)), BACK)
		draw_rect(Rect2(top_left, Vector2(size.x * f, size.y)), Palette.DANGER.lerp(Palette.PLAYER, f))
