class_name Palette
extends RefCounted
## Shared colours so the board, effects and UI read as one art direction.
## Values above 1.0 bloom when HDR 2D glow is on (Forward+).

const BG := Color(0.035, 0.04, 0.075)
const BOARD := Color(0.06, 0.07, 0.13)
const GRID_DOT := Color(0.14, 0.17, 0.3)
const WALL := Color(0.15, 0.17, 0.3)
const WALL_EDGE := Color(0.33, 0.38, 0.65)
const SNAKE_HEAD := Color(0.24, 1.0, 0.69)
const SNAKE_TAIL := Color(0.16, 0.48, 1.0)
const FOOD := Color(1.0, 0.24, 0.6)
const GOLD := Color(1.0, 0.82, 0.24)
const CHASER := Color(1.0, 0.42, 0.24)
const PATROLLER := Color(0.7, 0.42, 1.0)
const DANGER := Color(1.0, 0.2, 0.33)
const PORTAL := Color(0.3, 0.9, 1.0)
const GHOST := Color(0.55, 0.75, 1.0)
const VENOM := Color(0.6, 1.0, 0.2)
const TEXT := Color(0.9, 0.93, 1.0)
const TEXT_DIM := Color(0.55, 0.6, 0.8)


static func glow(c: Color, amount: float = 1.6) -> Color:
	return Color(c.r * amount, c.g * amount, c.b * amount, c.a)
