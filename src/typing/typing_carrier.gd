class_name TypingCarrier
extends Node2D
## One typing-mode word carrier: an enemy sprite flying towards the ship with
## a placeholder word tag above it. The director owns movement timing; the
## approach Callable is the seam for the later lane/lattice/vein layouts.

const TAG_FONT_SIZE := 18
const TAG_GAP := 10.0
const FALLBACK_RADIUS := 16.0
const TYPED_COLOUR := Color.CYAN
const UNTYPED_COLOUR := Color.WHITE
const TAG_SHADOW := Color(0.0, 0.0, 0.0, 0.8)

var target_id := 0
var enemy: EnemyDef
var word := ""
var age := 0.0
## Returns the carrier position for an age in seconds. The default installed
## by setup() is a straight spawn -> target line at the given speed.
var approach: Callable

var _spawn := Vector2.ZERO
var _target := Vector2.ZERO
var _speed := 0.0
var _progress := 0
var _sprite: SkinnedSprite
var _fallback := true


func setup(p_target_id: int, p_enemy: EnemyDef, p_word: String, spawn: Vector2, target: Vector2, speed: float) -> void:
	target_id = p_target_id
	enemy = p_enemy
	word = p_word
	age = 0.0
	_spawn = spawn
	_target = target
	_speed = maxf(speed, 0.0)
	position = spawn
	if not approach.is_valid():
		approach = Callable(self, "_straight_approach")
	_build_sprite()
	queue_redraw()


func advance(dt: float) -> void:
	age += dt
	if approach.is_valid():
		position = approach.call(age)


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
	EventBus.skin_changed.connect(func(_id: String, _n: String) -> void: _refresh_art_fallback())


func _refresh_art_fallback() -> void:
	_fallback = enemy == null or SkinLibrary.lookup(enemy.sprite_key).is_empty()
	if _sprite != null:
		_sprite.visible = not _fallback
	queue_redraw()


func _draw() -> void:
	if _fallback:
		var radius := FALLBACK_RADIUS
		var colour := Palette.ENEMY
		if enemy != null:
			radius = maxf(FALLBACK_RADIUS, maxf(enemy.size.x, enemy.size.y) * 0.4)
			if enemy.tint != Color.WHITE:
				colour = enemy.tint
		draw_circle(Vector2.ZERO, radius, colour)
		draw_arc(Vector2.ZERO, radius, 0.0, TAU, 24, Palette.ENEMY_ALT, 2.0)
	_draw_word_tag()


func _draw_word_tag() -> void:
	if word.is_empty():
		return
	var font := ThemeDB.fallback_font
	var width := font.get_string_size(word, HORIZONTAL_ALIGNMENT_LEFT, -1, TAG_FONT_SIZE).x
	var height := enemy.size.y * 0.5 if enemy != null else FALLBACK_RADIUS
	var at := Vector2(-width * 0.5, -height - TAG_GAP)
	draw_string(font, at + Vector2(1, 1), word, HORIZONTAL_ALIGNMENT_LEFT, -1, TAG_FONT_SIZE, TAG_SHADOW)
	var typed := word.substr(0, _progress)
	var rest := word.substr(_progress)
	if not typed.is_empty():
		draw_string(font, at, typed, HORIZONTAL_ALIGNMENT_LEFT, -1, TAG_FONT_SIZE, TYPED_COLOUR)
	if not rest.is_empty():
		var typed_width := font.get_string_size(typed, HORIZONTAL_ALIGNMENT_LEFT, -1, TAG_FONT_SIZE).x
		draw_string(font, at + Vector2(typed_width, 0), rest, HORIZONTAL_ALIGNMENT_LEFT, -1, TAG_FONT_SIZE, UNTYPED_COLOUR)
