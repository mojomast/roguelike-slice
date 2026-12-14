class_name TrainingSession
extends RefCounted
## Sandbox configuration for a training run. The sandbox sector is region 1's
## stage with no level track and no typing segments, so the held director, the
## track and the typing clock cannot move on while a lesson waits. The real
## run that follows starts region 1 from zero.

## Fixed so every training run looks the same. Never posted anywhere.
const SEED := 4_040_404
const SECTOR_NAME := "Training"
const TYPE_SEGMENT_ID := &"training_type"
## Long enough to finish TYPE_WORDS at a slow pace; the lesson ends it early.
const TYPE_SEGMENT_S := 40.0
const TYPE_LIVE_WORDS := 2
const TYPE_GLYPH_RATE := 0.25
const DART: EnemyDef = preload("res://data/enemies/dart.tres")
## Short words first so a new typist meets the mechanic, longer ones so every
## difficulty band still finds a pick.
const WORDS := [
	"pew", "zap", "ion", "orb", "neon", "dash", "beam", "nova", "warp", "jolt",
	"pulse", "laser", "flare", "comet", "plasma", "photon", "shield", "rocket",
	"thruster", "starship", "particle", "hyperdrive",
]


static func sandbox_stage(base: StageDef) -> StageDef:
	if base == null:
		return null
	var stage := base.duplicate(false) as StageDef
	var none: Array[TypingSegmentDef] = []
	stage.typing_segments = none
	return stage


static func typing_segment() -> TypingSegmentDef:
	var bank := WordBankDef.new()
	bank.id = &"training_words"
	bank.theme = "training"
	bank.words = PackedStringArray(WORDS)
	var segment := TypingSegmentDef.new()
	segment.id = TYPE_SEGMENT_ID
	segment.trigger = TypingSegmentDef.Trigger.TIME
	segment.duration = TYPE_SEGMENT_S
	segment.approach = TypingSegmentDef.Approach.LANES
	segment.word_bank = bank
	var roster: Array[EnemyDef] = [DART]
	segment.roster = roster
	segment.max_live_words = TYPE_LIVE_WORDS
	segment.glyph_shot_rate = TYPE_GLYPH_RATE
	return segment


## `--training` opens training at boot, `--training=dash,parry` drills those
## lessons, `--training-demo[=ids]` lets TrainingBot play them for captures.
static func parse_cli(args: PackedStringArray) -> Dictionary:
	var out := {"training": false, "demo": false, "lessons": PackedStringArray()}
	for arg in args:
		var demo := arg.begins_with("--training-demo")
		if not demo and not arg.begins_with("--training"):
			continue
		out["training"] = true
		out["demo"] = demo
		if arg.contains("="):
			var lessons := PackedStringArray()
			for id in arg.get_slice("=", 1).split(",", false):
				if is_lesson(id.strip_edges()):
					lessons.append(id.strip_edges())
			out["lessons"] = lessons
	return out


## Lesson ids in course order.
static func lesson_ids() -> PackedStringArray:
	return TutorialCatalog.step_ids()


static func is_lesson(id: String) -> bool:
	return lesson_ids().has(id)
