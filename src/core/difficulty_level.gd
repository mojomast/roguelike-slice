class_name DifficultyLevel
extends RefCounted
## Player-facing difficulty for a whole run. NORMAL is the identity: every
## multiplier is 1, every bonus is 0, and the run stays on the ranked boards.
## The other levels are read through DifficultyBridge, which multiplies them
## with Pew Pressure rules and with DifficultyDirector. They never replace
## those systems.
##
## STORY and EASY are casual. They are marked on the results screen and kept
## off the ranked and daily boards.

enum Id { STORY, EASY, NORMAL, HARD }

const COUNT := 4
const DEFAULT := Id.NORMAL

const NAMES: Array[String] = ["story", "easy", "normal", "hard"]
const LABELS: Array[String] = ["Story", "Easy", "Normal", "Hard"]

## Enemy bullet speed. Applied on top of rules.bullet_speed_mult and the
## dynamic-difficulty bullet scale.
const BULLET_SPEED: Array[float] = [0.60, 0.75, 1.0, 1.18]
## Enemy fire rate and stage spawn density. Below 1 means slower fire and
## a slower spawn clock.
const FIRE_RATE: Array[float] = [0.60, 0.75, 1.0, 1.15]
## Fraction of a life one hit removes. The ship loses a life at 1. A value
## of 1 or more is still a single hit, because a life has no extra health.
const DAMAGE_TAKEN: Array[float] = [0.25, 0.50, 1.0, 1.15]
## Added to RunState.start_lives() at run start. 0 leaves the stock alone.
const EXTRA_LIVES: Array[int] = [4, 0, 0, 0]
## Scales the respawn invulnerability window. 1 leaves RESPAWN_INVULN as-is.
const INVULN_SCALE: Array[float] = [1.80, 1.50, 1.0, 0.85]
## Added to the 0..1 rank after it is clamped, then clamped again, and passed
## to TelegraphPlanner. Negative keeps the warning lead longer. 0 means the
## planner receives the raw rank, including values above 1.
const TELEGRAPH_BIAS: Array[float] = [-0.55, -0.30, 0.0, 0.20]
## Scales authored boss telegraph seconds (the emitter warning). 1 leaves
## the phase value untouched.
const TELEGRAPH_SCALE: Array[float] = [1.40, 1.22, 1.0, 0.88]
## Multiplies scrap gained. 1 leaves ScrapEconomy.earn() on its exact path.
const SCRAP_MULT: Array[float] = [1.50, 1.25, 1.0, 0.85]
## Added to ContinueRules.MAX_CONTINUES. 0 leaves the stock allowance.
const BONUS_CONTINUES: Array[int] = [1, 0, 0, 0]


static func clamp_id(id: int) -> int:
	return clampi(id, 0, COUNT - 1)


static func id_name(id: int) -> String:
	return NAMES[clamp_id(id)]


static func label(id: int) -> String:
	return LABELS[clamp_id(id)]


## Unknown text is NORMAL, so a missing or old record stays on the identity.
static func from_name(text: String) -> int:
	var at := NAMES.find(text.strip_edges().to_lower())
	return at if at >= 0 else DEFAULT


static func bullet_speed(id: int) -> float:
	return BULLET_SPEED[clamp_id(id)]


static func fire_rate(id: int) -> float:
	return FIRE_RATE[clamp_id(id)]


static func damage_taken(id: int) -> float:
	return DAMAGE_TAKEN[clamp_id(id)]


static func extra_lives(id: int) -> int:
	return EXTRA_LIVES[clamp_id(id)]


static func invuln_scale(id: int) -> float:
	return INVULN_SCALE[clamp_id(id)]


static func telegraph_bias(id: int) -> float:
	return TELEGRAPH_BIAS[clamp_id(id)]


static func telegraph_scale(id: int) -> float:
	return TELEGRAPH_SCALE[clamp_id(id)]


static func scrap_mult(id: int) -> float:
	return SCRAP_MULT[clamp_id(id)]


static func bonus_continues(id: int) -> int:
	return BONUS_CONTINUES[clamp_id(id)]


## STORY and EASY are off the ranked and daily boards.
static func ranked(id: int) -> bool:
	return clamp_id(id) >= Id.NORMAL


## Rank passed into TelegraphPlanner. NORMAL returns `rank` unchanged so the
## planner sees the same number it does today, including values above 1.
static func telegraph_difficulty(rank: float, id: int) -> float:
	var level := clamp_id(id)
	if level == Id.NORMAL:
		return rank
	return clampf(clampf(rank, 0.0, 1.0) + TELEGRAPH_BIAS[level], 0.0, 1.0)
