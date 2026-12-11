class_name Palette
extends RefCounted
## Shared colours for placeholder art, VFX and UI so everything reads as one
## art direction. Values above 1.0 bloom when HDR 2D glow is on (Forward+).

const BG := Color(0.02, 0.025, 0.06)
const PLAYER := Color(0.35, 0.95, 1.0)
const PLAYER_ACCENT := Color(1.0, 0.55, 0.2)
const OPTION := Color(1.0, 0.6, 0.15)
const PLAYER_BULLET := Color(0.5, 1.0, 1.0)
const LASER := Color(0.45, 0.8, 1.0)
const MISSILE := Color(1.0, 0.85, 0.4)
const ENEMY := Color(1.0, 0.35, 0.45)
const ENEMY_ALT := Color(0.75, 0.45, 1.0)
const ENEMY_BULLET := Color(1.0, 0.3, 0.75)
const ENEMY_BULLET_ALT := Color(1.0, 0.7, 0.25)
const BOSS := Color(0.85, 0.3, 0.55)
const CORE := Color(0.3, 1.0, 0.6)
const CAPSULE := Color(1.0, 0.3, 0.2)
const SHIELD := Color(0.4, 0.75, 1.0)
const GOLD := Color(1.0, 0.82, 0.24)
const DANGER := Color(1.0, 0.2, 0.33)
const TEXT := Color(0.9, 0.93, 1.0)
const TEXT_DIM := Color(0.55, 0.6, 0.8)


static func glow(c: Color, amount: float = 1.6) -> Color:
	return Color(c.r * amount, c.g * amount, c.b * amount, c.a)
