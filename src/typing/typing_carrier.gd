class_name TypingCarrier
extends Node2D
## One typing-mode word carrier: an enemy sprite flying towards the ship.
## The director owns movement timing and the separate TypingWordTags draw the
## word; the approach Callable is the seam for the lane/lattice/vein layouts.

const FALLBACK_RADIUS := 16.0
const LOCKED_ALPHA := 0.38
const ABILITY_COLOUR := Color(1.0, 0.74, 0.16)
const ABILITY_RIM := Color(1.0, 0.95, 0.52)
const ABILITY_ICON_DIR := "res://assets/ui/typing/abilities"

static var _ability_icons: Dictionary = {}

var target_id := 0
var enemy: EnemyDef
var word := ""
var age := 0.0
## Ability command carried by this ship, or empty for a normal roster enemy.
var ability: StringName = &""
## True when this word is visible but not yet typeable (sequential boss
## phrases). Locked carriers are dimmed; the engine remains the source of
## truth for whether input can lock them.
var locked := false
## Multiplies ageing, used by timed approach-speed effects.
var speed_scale := 1.0
## Returns the carrier position for an age in seconds. The default installed
## by setup() is a straight spawn -> target line at the given speed.
var approach: Callable
## Keeps the RefCounted path object alive for as long as its Callable is installed.
var approach_source: RefCounted

var _spawn := Vector2.ZERO
var _target := Vector2.ZERO
var _speed := 0.0
var _progress := 0
var _sprite: SkinnedSprite
var _fallback := true


func setup(p_target_id: int, p_enemy: EnemyDef, p_word: String, spawn: Vector2, target: Vector2, speed: float,
		p_ability: StringName = &"") -> void:
	target_id = p_target_id
	enemy = p_enemy
	word = p_word
	ability = p_ability
	age = 0.0
	speed_scale = 1.0
	locked = false
	modulate = Color.WHITE
	_spawn = spawn
	_target = target
	_speed = maxf(speed, 0.0)
	if not approach.is_valid():
		approach = Callable(self, "_straight_approach")
	position = approach.call(0.0)
	_build_sprite()
	queue_redraw()


## Ability words carry no enemy def or sprite; they draw as a golden diamond.
func setup_ability(p_target_id: int, p_ability: StringName, p_word: String, spawn: Vector2, target: Vector2,
		speed: float) -> void:
	setup(p_target_id, null, p_word, spawn, target, speed, p_ability)


func advance(dt: float) -> void:
	age += dt * speed_scale
	if approach.is_valid():
		position = approach.call(age)
	_frame_art()


func _frame_art() -> void:
	if _sprite != null:
		_sprite.position = TypingFlight.project(global_position) - global_position
	if _fallback:
		queue_redraw()


func set_locked(value: bool) -> void:
	locked = value
	modulate = Color(1.0, 1.0, 1.0, LOCKED_ALPHA) if locked else Color.WHITE
	queue_redraw()


func set_progress(n: int) -> void:
	var next := clampi(n, 0, word.length())
	if next == _progress:
		return
	_progress = next
	queue_redraw()


func distance_to(p: Vector2) -> float:
	return global_position.distance_to(p)


func _straight_approach(at_age: float) -> Vector2:
	return _spawn.move_toward(_target, _speed * at_age)


func _build_sprite() -> void:
	if enemy == null:
		return
	_sprite = SkinnedSprite.new()
	_sprite.name = "Sprite"
	_sprite.asset_key = enemy.sprite_key
	_sprite.size = enemy.size
	_sprite.flip_h = enemy.flip
	_sprite.tint = enemy.tint
	add_child(_sprite)


func _ready() -> void:
	_refresh_art_fallback()
	_frame_art()
	EventBus.skin_changed.connect(func(_id: String, _n: String) -> void: _refresh_art_fallback())


func _refresh_art_fallback() -> void:
	_fallback = enemy == null or SkinLibrary.lookup(enemy.sprite_key).is_empty()
	if _sprite != null:
		_sprite.visible = not _fallback
	queue_redraw()


func _draw() -> void:
	if not _fallback:
		return
	draw_set_transform(TypingFlight.project(global_position) - global_position)
	if ability != &"":
		var icon := _ability_icon(ability)
		if icon != null:
			var side := FALLBACK_RADIUS * 2.4
			draw_texture_rect(icon, Rect2(-side * 0.5, -side * 0.5, side, side), false)
			return
	if ability != &"" or enemy == null:
		var radius := FALLBACK_RADIUS + 4.0
		var points := PackedVector2Array([
			Vector2(0.0, -radius), Vector2(radius, 0.0), Vector2(0.0, radius), Vector2(-radius, 0.0),
		])
		draw_colored_polygon(points, ABILITY_COLOUR)
		for i in points.size():
			draw_line(points[i], points[(i + 1) % points.size()], ABILITY_RIM, 2.0)
		return
	var radius := FALLBACK_RADIUS
	var colour := Palette.ENEMY
	if enemy != null:
		radius = maxf(FALLBACK_RADIUS, maxf(enemy.size.x, enemy.size.y) * 0.4)
		if enemy.tint != Color.WHITE:
			colour = enemy.tint
	draw_circle(Vector2.ZERO, radius, colour)
	draw_arc(Vector2.ZERO, radius, 0.0, TAU, 24, Palette.ENEMY_ALT, 2.0)


static func _ability_icon(id: StringName) -> Texture2D:
	if _ability_icons.has(id):
		return _ability_icons[id] as Texture2D
	var path := "%s/ability_%s.png" % [ABILITY_ICON_DIR, String(id)]
	var tex: Texture2D = null
	if ResourceLoader.exists(path):
		tex = load(path) as Texture2D
	_ability_icons[id] = tex
	return tex
