class_name TypingDifficultyDef
extends Resource
## One typing-mode difficulty. Lives as a .tres in res://data/typing/difficulty/.
## Pure data: the TypingEngine reads every rule from here, so a new difficulty
## is a new file rather than a code branch.

## What a wrong key does to the current combo.
enum MistakeRule {
	NONE,
	STEP_AFTER_N,
	STEP,
	RESET,
}

@export var id: StringName
@export var display_name: String
## Every key counts as the correct next letter (teaching difficulty).
@export var any_key_counts: bool = false
@export var min_word_len: int = 3
@export var max_word_len: int = 8
@export var phrase_min_words: int = 2
@export var phrase_max_words: int = 4
## When false, matching ignores letter case.
@export var case_sensitive: bool = false
## When false, punctuation is stripped from target text before matching.
@export var require_punctuation: bool = false
@export var approach_speed_mult: float = 1.0
@export var glyph_shot_rate_mult: float = 1.0
@export var mistake_rule: MistakeRule = MistakeRule.NONE
## Used by STEP_AFTER_N; counts consecutive mistakes only.
@export var mistakes_before_step: int = 3
@export var mistake_resets_word: bool = false
## Combo counts at which tiers 1..5 start.
@export var combo_tiers: PackedInt32Array = PackedInt32Array([5, 10, 20, 35, 50])
@export var target_wpm: float = 20.0
