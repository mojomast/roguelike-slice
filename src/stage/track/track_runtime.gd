class_name TrackRuntime
extends RefCounted
## The live state of a LevelTrackDef during one sector: how far the camera
## has scrolled, how fast, whether the boss has locked the scroll, which
## segment is under the camera, and what the terrain looks like on screen.
## GameWorld steps it at the fixed tick; the streamer and components only
## read it. Pure data, so tests can drive it without a scene.

signal segment_entered(index: int)
signal set_piece_triggered(segment_index: int, piece: SetPieceDef, screen_pos: Vector2)
signal lock_changed(locked: bool)

const VIEW := LevelTrackDef.VIEW
## Set pieces fire when their centre reaches this screen x (where waves spawn).
const TRIGGER_X := 1340.0

var track: LevelTrackDef
var base_speed := 90.0
## Camera's left edge along the terrain plane.
var distance := 0.0
## 1 while scrolling, easing to 0 once the boss locks the scroll.
var speed_mult := 1.0
var locked := false
## Segment under the camera centre (-1 before the first step).
var current := -1
var _lock_ease := 1.5
var _fired: Dictionary = {}


func _init(p_track: LevelTrackDef, p_base_speed: float = 90.0) -> void:
	track = p_track
	base_speed = p_base_speed


## Scroll speed right now (px/s), including the boss lock.
func speed() -> float:
	return track.speed_at(distance, base_speed) * speed_mult


func step(dt: float) -> void:
	if locked and speed_mult > 0.0:
		speed_mult = maxf(0.0, speed_mult - dt / maxf(_lock_ease, 0.001))
	distance = minf(distance + speed() * dt, track.max_distance())
	var seg := track.segment_at(distance + VIEW.x * 0.5)
	if seg != current:
		current = seg
		segment_entered.emit(seg)
	_fire_set_pieces()


## Called when the boss spawns: the scroll eases to a stop over the arena's
## boss_lock_ease seconds.
func lock_for_boss() -> void:
	if locked:
		return
	locked = true
	var a := track.arena_index()
	var seg := track.segments[a if a >= 0 else track.segment_at(distance)]
	_lock_ease = seg.boss_lock_ease
	if _lock_ease <= 0.0:
		speed_mult = 0.0
	lock_changed.emit(true)


func screen_x_of(track_x: float) -> float:
	return track_x - distance


## (ceiling, floor) at a screen x. TerrainStrip.NONE where no segment there
## has terrain; an absent side is reported far off screen.
func terrain_at(screen_x: float) -> Vector2:
	var tx := distance + screen_x
	if tx < 0.0 or tx >= track.length():
		return TerrainStrip.NONE
	var i := track.segment_at(tx)
	var strip := track.segments[i].terrain
	if strip == null:
		return TerrainStrip.NONE
	var local := tx - track.start_of(i)
	return Vector2(strip.ceiling_at(local) if strip.has_ceiling() else TerrainStrip.NONE.x,
		strip.floor_at(local) if strip.has_floor() else TerrainStrip.NONE.y)


func inside_terrain(p: Vector2) -> bool:
	var t := terrain_at(p.x)
	return p.y < t.x or p.y > t.y


## True when a circle overlaps the terrain (sampled at its left, centre and
## right, which is plenty for slopes this gentle).
func touches_terrain(p: Vector2, radius: float) -> bool:
	for dx in [-radius, 0.0, radius]:
		var t := terrain_at(p.x + dx)
		if p.y - radius < t.x or p.y + radius > t.y:
			return true
	return false


func _fire_set_pieces() -> void:
	var right := distance + TRIGGER_X
	for i in range(maxi(current - 1, 0), mini(current + 3, track.size())):
		var start := track.start_of(i)
		if start > right:
			break
		var pieces := track.segments[i].set_pieces
		for j in pieces.size():
			var key := i * 1000 + j
			if _fired.has(key):
				continue
			var piece := pieces[j]
			var x := start + piece.at.x
			if x <= right:
				_fired[key] = true
				set_piece_triggered.emit(i, piece, Vector2(screen_x_of(x), piece.at.y))
