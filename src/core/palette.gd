class_name Palette
extends RefCounted
## The active level's colours, shared by placeholder art, VFX and UI so
## everything reads as one art direction. LevelLibrary calls apply() with the
## level's LevelPalette; defaults live in LevelPalette.

static var BG: Color
static var PLAYER: Color
static var PLAYER_ACCENT: Color
static var OPTION: Color
static var PLAYER_BULLET: Color
static var LASER: Color
static var MISSILE: Color
static var ENEMY: Color
static var ENEMY_ALT: Color
static var ENEMY_BULLET: Color
static var ENEMY_BULLET_ALT: Color
static var BOSS: Color
static var CORE: Color
static var CAPSULE: Color
static var SHIELD: Color
static var GOLD: Color
static var DANGER: Color
static var TEXT: Color
static var TEXT_DIM: Color

static var active: LevelPalette


static func _static_init() -> void:
	apply(null)


## null restores the defaults.
static func apply(p: LevelPalette) -> void:
	if p == null:
		p = LevelPalette.new()
	active = p
	BG = p.bg
	PLAYER = p.player
	PLAYER_ACCENT = p.player_accent
	OPTION = p.option
	PLAYER_BULLET = p.player_bullet
	LASER = p.laser
	MISSILE = p.missile
	ENEMY = p.enemy
	ENEMY_ALT = p.enemy_alt
	ENEMY_BULLET = p.enemy_bullet
	ENEMY_BULLET_ALT = p.enemy_bullet_alt
	BOSS = p.boss
	CORE = p.core
	CAPSULE = p.capsule
	SHIELD = p.shield
	GOLD = p.gold
	DANGER = p.danger
	TEXT = p.text
	TEXT_DIM = p.text_dim


static func glow(c: Color, amount: float = 1.6) -> Color:
	return Color(c.r * amount, c.g * amount, c.b * amount, c.a)
