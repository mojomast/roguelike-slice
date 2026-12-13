class_name TypingSegmentDef
extends Resource
## One typing-mode segment: a stretch of a level (or of a boss fight) where the
## player types instead of flying. Levels list them in StageDef.typing_segments
## and bosses refer to them by trigger and phase index.

## What starts the segment.
enum Trigger {
	TIME,
	MID_BOSS_PHASE,
	BOSS_PHASE,
}

## How incoming words are laid out on screen.
enum Approach {
	LANES,
	LATTICE,
	VEINS,
	PANELS,
	HEX,
}

## Bounds for max_live_words, shared with validate().
const MIN_LIVE_WORDS := 1
const MAX_LIVE_WORDS := 6

@export var id: StringName
@export var trigger: Trigger = Trigger.TIME
## Seconds after the segment's owner starts. Used by TIME only.
@export var at_time: float = 0.0
## Boss phase that opens the segment. Used by the boss triggers only.
@export var phase_index: int = 0
@export var duration: float = 18.0
@export var approach: Approach = Approach.LANES
@export var word_bank: WordBankDef
@export var roster: Array[EnemyDef] = []
## How many untyped words may be on screen at once.
@export var max_live_words: int = 6
## Glyph shots fired per second while the segment runs.
@export var glyph_shot_rate: float = 1.0
@export var phase: TypingPhaseDef


## Human-readable problems with this segment. Empty means valid.
func validate() -> PackedStringArray:
	var problems := PackedStringArray()
	if duration <= 0.0:
		problems.append("duration must be greater than 0")
	if word_bank == null:
		problems.append("word_bank must be set")
	if max_live_words < MIN_LIVE_WORDS or max_live_words > MAX_LIVE_WORDS:
		problems.append(
			"max_live_words must be %d..%d, got %d"
			% [MIN_LIVE_WORDS, MAX_LIVE_WORDS, max_live_words]
		)
	match trigger:
		Trigger.TIME:
			if at_time < 0.0:
				problems.append("TIME segment needs at_time >= 0")
			if roster.is_empty():
				problems.append("TIME segment needs a non-empty roster")
		Trigger.MID_BOSS_PHASE, Trigger.BOSS_PHASE:
			if phase_index < 0:
				problems.append("boss-triggered segment needs phase_index >= 0")
			if phase == null or phase.mechanic == TypingPhaseDef.Mechanic.NONE:
				problems.append(
					"boss-triggered segment needs a phase whose mechanic is not NONE"
				)
	return problems
