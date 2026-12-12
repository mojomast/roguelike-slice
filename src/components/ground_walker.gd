class_name GroundWalker
extends Mover
## Ground enemy: hugs the floor, walks toward the player's x and hops gaps.
## Extends Mover so a bespoke scene still fills the shared Mover slot, but
## overrides the movement recipe. Deterministic: the floor comes from the
## world (terrain_height_at when a track provides a floor, otherwise floor_y),
## never RNG.

const DEFAULT_FLOOR_Y := 640.0
const DEFAULT_WALK_SPEED := 70.0
const DEFAULT_HOP_SPEED := 280.0
const DEFAULT_HOP_GRAVITY := 900.0
## A surface this much lower than the current one counts as a gap to hop.
const DEFAULT_GAP_DROP := 10.0
const DEFAULT_GAP_LOOKAHEAD := 24.0
## Floor y values at or above this (such as TerrainStrip.NONE.y) mean no floor.
const MAX_VALID_FLOOR_Y := 5000.0
const MIN_AXIS := 0.001

## Floor line used until the terrain track exists.
@export var floor_y: float = DEFAULT_FLOOR_Y
@export var walk_speed: float = DEFAULT_WALK_SPEED
## Upward speed of a gap hop, px/s.
@export var hop_speed: float = DEFAULT_HOP_SPEED
@export var hop_gravity: float = DEFAULT_HOP_GRAVITY
@export var gap_drop: float = DEFAULT_GAP_DROP
## How far ahead to sample the ground when looking for a gap.
@export var gap_lookahead: float = DEFAULT_GAP_LOOKAHEAD

## -1 faces left, 1 faces right. Mirrors the sprite's flip_h.
var facing := -1
var airborne := false
var vertical_speed := 0.0

var _grounded := false
var _has_terrain := false
var _sprite: SkinnedSprite


func _ready() -> void:
	var parent := get_parent()
	if parent is Entity:
		_sprite = (parent as Entity).get_component(SkinnedSprite) as SkinnedSprite


## Launches a hop; ignored while already in the air.
func hop() -> void:
	if airborne:
		return
	airborne = true
	vertical_speed = -hop_speed


func tick(dt: float, world: WorldContext) -> void:
	var body := get_parent() as Node2D
	if body == null:
		return
	_has_terrain = world != null and world.has_method("terrain_height_at")
	var p := body.position
	if not _grounded:
		_grounded = true
		p.y = _ground_at(p.x, world)
	_turn_toward(world.player_pos.x - p.x)
	if not airborne and _has_terrain:
		var here := _terrain_floor_at(p.x, world)
		var ahead := _terrain_floor_at(p.x + float(facing) * gap_lookahead, world)
		if is_finite(here) and (not is_finite(ahead) or ahead - here > gap_drop):
			hop()
	p.x += float(facing) * walk_speed * dt
	var ground := _ground_at(p.x, world)
	if airborne:
		vertical_speed += hop_gravity * dt
		p.y += vertical_speed * dt
		if p.y >= ground:
			p.y = ground
			vertical_speed = 0.0
			airborne = false
	else:
		p.y = ground
	body.position = p


func _turn_toward(dx: float) -> void:
	if absf(dx) <= MIN_AXIS:
		return
	facing = 1 if dx > 0.0 else -1
	if _sprite:
		_sprite.flip_h = facing < 0


## Real terrain floor y at x, or INF when no valid floor exists there.
func _terrain_floor_at(x: float, world: WorldContext) -> float:
	if not _has_terrain:
		return INF
	var h: Variant = world.call("terrain_height_at", x)
	if h is Vector2:
		var floor_h: float = (h as Vector2).y
		return floor_h if floor_h < MAX_VALID_FLOOR_Y else INF
	if h is float or h is int:
		return float(h)
	return INF


func _ground_at(x: float, world: WorldContext) -> float:
	var floor_h := _terrain_floor_at(x, world)
	return floor_h if is_finite(floor_h) else floor_y
