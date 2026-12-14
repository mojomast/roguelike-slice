class_name GhostShip
extends Node2D
## Draws two cosmetic reads of a GhostTrail: a fading afterimage of the ship
## that is flying now, and the packed best-run ghost when one has been saved.
## Positions come from the trails. This node never writes gameplay state.

const AFTERIMAGES := 6
const HULL := Color(0.55, 0.95, 1.0, 1.0)

var live: GhostTrail
var best: GhostTrail
var elapsed := 0.0


func _ready() -> void:
	z_index = -5
	show_behind_parent = true


func _process(delta: float) -> void:
	var world := get_parent() as GameWorld
	if world == null or world.player == null or not world.running:
		return
	if world.controller != null and not world.controller.alive:
		return
	capture(delta, world.player.position)


## Records one step and redraws. Tests call this directly; play uses _process.
func capture(dt: float, pos: Vector2) -> void:
	elapsed += dt
	if live != null:
		live.record(elapsed, pos)
	queue_redraw()


## Where the best-run ghost sits for the current run clock.
func best_position() -> Vector2:
	if best == null or best.sample_count() == 0:
		return Vector2.INF
	return best.position_at(elapsed)


## How many afterimage stamps the current trail can draw.
func afterimage_count() -> int:
	if live == null:
		return 0
	return mini(AFTERIMAGES, live.sample_count())


func _draw() -> void:
	if live != null and live.sample_count() >= 2:
		var now := live.duration()
		for i in AFTERIMAGES:
			var t := now - float(i + 1) * GhostTrail.SAMPLE_DT
			if t < 0.0:
				break
			var fade := 0.32 * (1.0 - float(i) / float(AFTERIMAGES))
			_chevron(live.position_at(t), Color(HULL.r, HULL.g, HULL.b, fade), 0.82)
	if best != null and best.sample_count() >= 2:
		_chevron(best.position_at(elapsed), Color(Palette.PLAYER_ACCENT.r, Palette.PLAYER_ACCENT.g, Palette.PLAYER_ACCENT.b, 0.5), 1.0)


func _chevron(at: Vector2, color: Color, scale: float) -> void:
	var nose := at + Vector2(16.0 * scale, 0.0)
	var top := at + Vector2(-10.0 * scale, -7.0 * scale)
	var mid := at + Vector2(-4.0 * scale, 0.0)
	var bot := at + Vector2(-10.0 * scale, 7.0 * scale)
	draw_colored_polygon(PackedVector2Array([nose, top, mid, bot]), color)
